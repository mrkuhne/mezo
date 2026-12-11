package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.ChatSearchHit;
import io.mrkuhne.mezo.api.dto.ChatSearchResponse;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.repository.DenseMemoryQuery;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryQueryEmbedder;
import io.mrkuhne.mezo.feature.companion.repository.ChatSearchQuery;
import io.mrkuhne.mezo.feature.companion.repository.MemoryEmbeddingRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * mezo-r36n9.315: Boop chat search. Word part — every visible message or conversation title containing the query as
 * an accent- and case-insensitive fragment, newest first. Meaning part — the nearest per-turn chat memories
 * ({@code memory_item.source_kind = chat_turn}, already embedded by the memory platform), landing on the turn's
 * question. A failed or slow embedding never fails the search: the word hits come back with {@code meaningSkipped}.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ChatSearchService {

    static final int MIN_QUERY = 2;
    static final int MAX_QUERY = 200;
    static final int WORD_LIMIT = 20;
    static final int TITLE_LIMIT = 5;
    static final int MEANING_LIMIT = 8;
    static final int MEANING_CANDIDATES = 16;
    /**
     * Cosine distance above which a meaning hit is not about the topic: similarity 0.30. A two-word query sits further
     * from a whole chat turn than one turn from another (production chat_turn pairs: nearest-neighbour median 0.10,
     * all-pairs median 0.83), so it is looser than ambient recall's 0.55 similarity floor and a bit stricter than the
     * recall tool's 0.25. Closest first, at most {@link #MEANING_LIMIT}.
     */
    static final double MEANING_MAX_DISTANCE = 0.70;

    private final ChatSearchQuery query;
    private final DenseMemoryQuery denseMemoryQuery;
    private final ObjectProvider<MemoryQueryEmbedder> embedder;
    private final MemoryPlatformProperties memoryProperties;
    private final OwnerToday ownerToday;

    public ChatSearchResponse search(UUID user, String raw) {
        String q = raw == null ? "" : raw.strip();
        if (q.length() < MIN_QUERY || q.length() > MAX_QUERY) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("COMPANION_SEARCH_QUERY_INVALID").build(), HttpStatus.BAD_REQUEST);
        }
        String pattern = q.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_");
        List<ChatSearchHit> hits = new ArrayList<>();
        Set<UUID> seenMessages = new HashSet<>();
        Set<UUID> conversationsWithHits = new HashSet<>();
        for (ChatSearchQuery.MessageRow row : query.messagesContaining(user, pattern, WORD_LIMIT)) {
            var snippet = ChatSearchSnippet.around(row.content(), q);
            hits.add(hit(row, snippet, ChatSearchHit.KindEnum.WORD));
            seenMessages.add(row.messageId());
            conversationsWithHits.add(row.conversationId());
        }
        for (ChatSearchQuery.TitleRow row : query.titlesContaining(user, pattern, TITLE_LIMIT)) {
            if (conversationsWithHits.contains(row.conversationId())) {
                continue;
            }
            var snippet = ChatSearchSnippet.around(row.title(), q);
            hits.add(ChatSearchHit.builder().conversationId(row.conversationId()).conversationTitle(row.title())
                    .at(row.at()).snippet(snippet.text()).highlights(snippet.highlights())
                    .kind(ChatSearchHit.KindEnum.WORD).build());
        }
        Optional<List<ChatSearchHit>> meaning = meaning(user, q, seenMessages);
        meaning.ifPresent(hits::addAll);
        return ChatSearchResponse.builder().hits(hits).meaningSkipped(meaning.isEmpty()).build();
    }

    private Optional<List<ChatSearchHit>> meaning(UUID user, String q, Set<UUID> seenMessages) {
        MemoryQueryEmbedder available = embedder.getIfAvailable();
        if (available == null) {
            return Optional.empty();
        }
        Optional<float[]> vector;
        try {
            vector = available.embed(q);
        } catch (RuntimeException e) {
            log.warn("chat search: meaning embedding failed: {}", e.getMessage());
            return Optional.empty();
        }
        if (vector.isEmpty()) {
            return Optional.empty();
        }
        List<DenseMemoryQuery.Hit> near;
        try {
            near = denseMemoryQuery.nearest(user, MemoryEmbeddingRepository.toVectorLiteral(vector.get()),
                    memoryProperties.servingEmbeddingVersion(), ownerToday.today(), null, MEANING_CANDIDATES, "chat_turn");
        } catch (RuntimeException e) {
            log.warn("chat search: meaning lookup failed: {}", e.getMessage());
            return Optional.empty();
        }
        Map<UUID, Double> bySource = new LinkedHashMap<>();
        for (DenseMemoryQuery.Hit hit : near) {
            if (hit.distance() <= MEANING_MAX_DISTANCE && hit.sourceId() != null) {
                bySource.putIfAbsent(hit.sourceId(), hit.distance());
            }
        }
        Map<UUID, ChatSearchQuery.MessageRow> landing = new LinkedHashMap<>();
        query.turnQuestions(user, bySource.keySet()).forEach(t -> landing.put(t.sourceId(), t.landing()));
        List<ChatSearchHit> out = new ArrayList<>();
        Set<UUID> used = new HashSet<>(seenMessages);
        for (UUID source : bySource.keySet()) {
            ChatSearchQuery.MessageRow row = landing.get(source);
            if (row == null || used.contains(row.messageId()) || used.contains(source)) {
                continue;
            }
            used.add(row.messageId());
            out.add(hit(row, ChatSearchSnippet.lead(row.content()), ChatSearchHit.KindEnum.MEANING));
            if (out.size() == MEANING_LIMIT) {
                break;
            }
        }
        return Optional.of(out);
    }

    private static ChatSearchHit hit(ChatSearchQuery.MessageRow row, ChatSearchSnippet.Snippet snippet,
                                     ChatSearchHit.KindEnum kind) {
        OffsetDateTime at = row.at();
        return ChatSearchHit.builder().conversationId(row.conversationId()).conversationTitle(row.conversationTitle())
                .messageId(row.messageId()).role(ChatSearchHit.RoleEnum.fromValue(row.role())).at(at)
                .snippet(snippet.text()).highlights(snippet.highlights()).kind(kind).build();
    }
}
