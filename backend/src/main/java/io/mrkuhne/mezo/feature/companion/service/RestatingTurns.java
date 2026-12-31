package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery.Turn;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * mezo-r36n9.485.24 ({@code forget-complete}): the earlier chat turns that restate something forgotten. A fact names only
 * the message it was LEARNED from; an answer that repeated it, or a message that merely reinforced it, has no link to
 * it — so the turns are read. Each message and answer is cut into sentences and clauses: a whole answer is about many
 * things, and one sentence of it would never come near the forgotten text's vector.
 *
 * <p>A piece counts when it contains the forgotten text word for word or is close to it ({@link #restates}) — unless a
 * fact he still wants known is at least as close to it: then it is that fact's sentence. Reads only; throws when the
 * embedding provider is down (the propagation job is retried).
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class RestatingTurns {

    /** Turns read per forget, the closest first. */
    static final int MAX_TURNS = 500;
    /**
     * Cosine from which a piece restates the forgotten text, measured on real vectors of invented turns
     * (AtlasRestatingTurnsTest). Lower than the relearn veto on purpose: that one silently drops what he says NOW, this
     * one takes an old turn out of the memory search, and a rewording left behind brings the forgotten thing back.
     */
    public static final double SIMILARITY = 0.70;
    /** Texts per embedding request. */
    private static final int BATCH = 256;
    private static final int MIN_WORDS = 2;

    /** A clause ends at a comma, semicolon, colon or dash that is followed by a space („2,5 liter” is one number). */
    private static final Pattern CLAUSE = Pattern.compile("[,;:]\\s+|\\s+[–—-]\\s+");
    private static final Pattern MARKUP = Pattern.compile("[*_#`>|]+");
    private static final Pattern NOT_WORD = Pattern.compile("[^\\p{L}\\p{N}]+");

    private final ForgetPropagationQuery query;
    private final EmbeddingPort embeddingPort;
    private final KnowledgeFactRepository facts;
    private final OwnerToday ownerToday;
    private final MemoryPlatformProperties platform;
    private final AtlasMemoryProperties atlas;

    /** The user messages whose turn restates a forgotten text of {@code vetoIds}, and the days they were said on. */
    public record Found(List<UUID> userMessageIds, Set<LocalDate> days) {
        static final Found NONE = new Found(List.of(), Set.of());
    }

    public Found find(UUID userId, Collection<UUID> vetoIds) {
        List<String> forgotten = query.vetoKeys(userId, vetoIds);
        if (!atlas.forgetCompleteActive() || forgotten.isEmpty()) {
            return Found.NONE;
        }
        List<Turn> turns = query.visibleTurnsClosestTo(userId, vetoIds, platform.servingEmbeddingVersion(), MAX_TURNS);
        if (turns.size() == MAX_TURNS) {
            log.info("Forget sweep of user {} read the {} closest turns only", userId, MAX_TURNS);
        }
        List<UUID> hits = new ArrayList<>();
        Set<LocalDate> days = new LinkedHashSet<>();
        List<Turn> open = new ArrayList<>();
        Map<UUID, List<String>> pieces = new HashMap<>();
        for (Turn turn : turns) {
            if (forgotten.stream().anyMatch(text -> contains(turn.said(), text) || contains(turn.answered(), text))) {
                hit(turn, hits, days);
                continue;
            }
            Set<String> own = new LinkedHashSet<>(pieces(turn.said()));
            own.addAll(pieces(turn.answered()));
            pieces.put(turn.messageId(), List.copyOf(own));
            open.add(turn);
        }
        Map<String, float[]> vectors = embed(forgotten, open.stream().flatMap(t -> pieces.get(t.messageId()).stream()).toList());
        Set<String> close = closeTo(userId, forgotten, vectors);
        for (Turn turn : open) {
            if (pieces.get(turn.messageId()).stream().anyMatch(close::contains)) {
                hit(turn, hits, days);
            }
        }
        if (!hits.isEmpty()) {
            log.info("Forget sweep of user {}: {} of {} earlier turn(s) restate it", userId, hits.size(), turns.size());
        }
        return new Found(hits, days);
    }

    private void hit(Turn turn, List<UUID> hits, Set<LocalDate> days) {
        hits.add(turn.messageId());
        days.add(turn.at().atZone(ownerToday.zone()).toLocalDate());
    }

    /** The pieces that say a forgotten text, and no living fact better. */
    private Set<String> closeTo(UUID userId, List<String> forgotten, Map<String, float[]> vectors) {
        Map<String, Double> close = new HashMap<>();
        vectors.forEach((piece, vector) -> {
            double best = forgotten.contains(piece) ? -1 : forgotten.stream().mapToDouble(text -> {
                double cosine = FactNeighbourLookup.dot(vector, vectors.get(text));
                return restates(text, piece, cosine, atlas.forgetVetoSimilarity()) ? cosine : -1;
            }).max().orElse(-1);
            if (best > 0) {
                close.put(piece, best);
            }
        });
        if (close.isEmpty()) {
            return Set.of();
        }
        LocalDate today = ownerToday.today();
        List<String> living = facts.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId)
                .stream().filter(KnowledgeFactEntity::isIncludeInPrompt).filter(f -> CurrentFactRule.isCurrent(f, today))
                .map(f -> MemoryForgetVetoEntity.factTextVetoKey(f.getFactText())).distinct().toList();
        Map<String, float[]> livingVectors = embed(living, List.of());
        Set<String> out = new LinkedHashSet<>();
        close.forEach((piece, similarity) -> {
            if (best(vectors.get(piece), living, livingVectors) < similarity) {
                out.add(piece);
            }
        });
        return out;
    }

    /**
     * Whether {@code piece} at {@code cosine} says the {@code forgotten} text again. Under the relearn veto a piece whose
     * numbers or negation differ is another statement („napi 3 kávé” / „napi 2 kávé”).
     */
    public static boolean restates(String forgotten, String piece, double cosine, double veto) {
        return cosine >= veto || cosine >= SIMILARITY && !FactNeighbourLookup.saidDiffers(forgotten, piece);
    }

    private static double best(float[] vector, List<String> texts, Map<String, float[]> vectors) {
        return texts.stream().mapToDouble(t -> FactNeighbourLookup.dot(vector, vectors.get(t))).max().orElse(-1);
    }

    private Map<String, float[]> embed(List<String> first, List<String> rest) {
        Set<String> distinct = new LinkedHashSet<>(first);
        distinct.addAll(rest);
        List<String> texts = List.copyOf(distinct);
        Map<String, float[]> out = new HashMap<>();
        for (int from = 0; from < texts.size(); from += BATCH) {
            List<String> batch = texts.subList(from, Math.min(from + BATCH, texts.size()));
            List<float[]> vectors = embeddingPort.embedDocuments(batch);
            for (int i = 0; i < batch.size(); i++) {
                out.put(batch.get(i), vectors.get(i));
            }
        }
        return out;
    }

    /** The sentences of {@code text} and, where a sentence has several, its clauses; each as a veto key is written. */
    public static List<String> pieces(String text) {
        Set<String> out = new LinkedHashSet<>();
        for (String line : text == null ? new String[0] : text.split("\\R")) {
            for (String sentence : RememberIntent.sentencesOf(MARKUP.matcher(line).replaceAll(" "))) {
                add(out, sentence);
                for (String clause : CLAUSE.split(sentence)) {
                    add(out, clause);
                }
            }
        }
        return List.copyOf(out);
    }

    private static void add(Set<String> out, String piece) {
        String key = MemoryForgetVetoEntity.factTextVetoKey(piece.strip().replaceAll("[.!?…]+$", ""));
        if (words(key).split(" ").length >= MIN_WORDS) {
            out.add(key);
        }
    }

    /** Whether {@code text} holds the forgotten text's words in a row (a one-word one is never matched this way). */
    static boolean contains(String text, String forgotten) {
        String needle = words(forgotten);
        return needle.contains(" ") && (" " + words(text) + " ").contains(" " + needle + " ");
    }

    private static String words(String text) {
        return text == null ? "" : NOT_WORD.matcher(MemoryForgetVetoEntity.normalizeFactText(text)).replaceAll(" ").strip();
    }
}
