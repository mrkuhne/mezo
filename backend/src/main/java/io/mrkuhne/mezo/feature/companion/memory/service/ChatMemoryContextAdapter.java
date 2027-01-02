package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.RefsEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContext;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContextItem;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.companion.memory.dto.QueryEmbedding;
import io.mrkuhne.mezo.feature.companion.memory.dto.QueryMode;
import io.mrkuhne.mezo.feature.companion.memory.dto.RecallPlan;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The one boundary between chat orchestration and long-term memory retrieval. Since Atlas 5.2a there is a single
 * recall (the unified one over {@code memory_item} + {@code memory_vector}); when it fails as a whole the turn
 * answers from the facts alone, and the failure is counted for the health check.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ChatMemoryContextAdapter {

    private final KnowledgeFactService knowledgeFactService;
    private final SensitivityGate gate;
    private final MemoryContextService memoryContextService;
    private final MemoryPlatformProperties properties;
    private final MemoryQueryAnalyzer queryAnalyzer;
    private final MemoryQueryEmbedder queryEmbedder;
    private final AtlasMemoryProperties atlas;
    private final RecallFallbackCounter fallbacks;

    /**
     * Atlas 4.4 (fast-recall): sends the question's embedding off while the turn reads everything else. {@code null}
     * when there is nothing to gain: switched off, the question needs no memory, or it leans on the conversation and
     * is rewritten before it is searched.
     */
    public QueryEmbedding startEmbedding(String question, List<CompanionLlm.Turn> history) {
        if (!atlas.fastRecall()
                || queryAnalyzer.analyze(question, history, atlas.queryIntent()).mode() != QueryMode.SELF_CONTAINED) {
            return null;
        }
        return queryEmbedder.start(question).orElse(null);
    }

    public ChatMemoryPayload resolve(
            UUID userId,
            UUID conversationId,
            String query,
            List<CompanionLlm.Turn> history,
            LocalDate today) {
        return resolve(userId, conversationId, query, history, today, null);
    }

    /**
     * {@code recallableFactIds} (mezo-r36n9.485.27): the facts outside the turn's picture, when the caller already
     * composed it — {@code null} leaves it to the fact retriever.
     */
    public ChatMemoryPayload resolve(
            UUID userId,
            UUID conversationId,
            String query,
            List<CompanionLlm.Turn> history,
            LocalDate today,
            java.util.Set<UUID> recallableFactIds) {
        return resolve(userId, conversationId, query, history, today, recallableFactIds, null);
    }

    /** Atlas 4.1 (context-budget): {@code plan} is the recall's share of the prompt — {@code null} = as before. */
    public ChatMemoryPayload resolve(
            UUID userId,
            UUID conversationId,
            String query,
            List<CompanionLlm.Turn> history,
            LocalDate today,
            java.util.Set<UUID> recallableFactIds,
            RecallPlan plan) {
        return resolve(userId, conversationId, query, history, today, recallableFactIds, plan, null);
    }

    /** Atlas 4.4 (fast-recall): {@code embedding} is what {@link #startEmbedding} started — {@code null} = nothing. */
    public ChatMemoryPayload resolve(
            UUID userId,
            UUID conversationId,
            String query,
            List<CompanionLlm.Turn> history,
            LocalDate today,
            java.util.Set<UUID> recallableFactIds,
            RecallPlan plan,
            QueryEmbedding embedding) {
        return resolve(new MemoryRequest(
                userId, ConsumerPolicy.CHAT_AMBIENT, query, List.copyOf(history), today,
                properties.serving().chatMaxTokens(), conversationId, false, recallableFactIds, plan)
                .withEmbedding(embedding));
    }

    /**
     * The search tool's recall (Atlas 4.2): {@code areas} = what the conversation and the tool's own query open;
     * {@code background} = Atlas is writing a message of its own, nobody waits (mezo-r36n9.485.51).
     */
    public ChatMemoryPayload search(UUID userId, UUID conversationId, String query, List<CompanionLlm.Turn> history,
            LocalDate today, OpenAreas areas, boolean background) {
        MemoryRequest request = new MemoryRequest(
                userId, ConsumerPolicy.CHAT_AMBIENT, query, List.copyOf(history), today,
                properties.serving().chatMaxTokens(), conversationId, false, null, null, areas);
        return resolve(background ? request.inBackground() : request);
    }

    private ChatMemoryPayload resolve(MemoryRequest request) {
        try {
            MemoryContext context = memoryContextService.retrieveForServing(request);
            List<RecalledMemoriesEnvelope.Item> items = context.items().stream()
                    .map(item -> disclosed(context.retrievalRunId(), item))
                    .toList();
            return new ChatMemoryPayload("", context.promptBlock(), context.refs(),
                    RecalledMemoriesEnvelope.ofOrNull(items), context.shortened());
        } catch (RuntimeException exception) {
            log.warn("Memory retrieval failed for conversation {}; the turn answers from the facts alone",
                    request.conversationId(), exception);
            fallbacks.increment(); // Atlas 5.1: the health check reports it (signal retrieval_fallback)
            return factsOnly(request);
        }
    }

    /**
     * What is left when the recall fails as a whole: the facts the question's areas allow. With the sensitivity gate
     * off every area is open ({@link SensitivityGate#forQuestion}), so this is every fact meant for the prompt. No
     * memories: nothing else reads them for a chat turn any more (Atlas 5.2a).
     */
    private ChatMemoryPayload factsOnly(MemoryRequest request) {
        OpenAreas areas = request.areas() != null ? request.areas()
                : gate.forQuestion(request.userId(), request.conversationId(), request.currentQuery());
        return new ChatMemoryPayload(
                knowledgeFactService.renderPromptBlock(request.userId(), areas), "", List.of(), null);
    }

    private static RecalledMemoriesEnvelope.Item disclosed(UUID retrievalRunId, MemoryContextItem item) {
        return new RecalledMemoriesEnvelope.Item(
                item.sourceKind(), item.sourceId(), item.occurredOn(), item.label(), item.content(),
                Math.clamp(item.score().finalScore(), 0.0, 1.0), retrievalRunId,
                item.retrievalResultId(), item.memoryItemId(), item.indicator());
    }

    public record ChatMemoryPayload(
            String factsBlock,
            String memoriesBlock,
            List<RefsEnvelope.Ref> refs,
            RecalledMemoriesEnvelope recalled,
            /** Atlas 4.1: indexes of the recalled items the block carries shortened. */
            java.util.Set<Integer> shortened) {

        public ChatMemoryPayload(String factsBlock, String memoriesBlock,
                List<RefsEnvelope.Ref> refs, RecalledMemoriesEnvelope recalled) {
            this(factsBlock, memoriesBlock, refs, recalled, java.util.Set.of());
        }

        /** Nothing was resolved — the turn deliberately skipped retrieval (spec 2026-09-16 §6.5). */
        public static ChatMemoryPayload empty() {
            return new ChatMemoryPayload("", "", List.of(), null);
        }
    }
}
