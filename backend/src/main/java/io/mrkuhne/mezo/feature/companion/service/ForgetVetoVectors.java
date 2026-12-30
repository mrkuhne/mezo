package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Atlas 1.3 (mezo-r36n9.485.3, {@code forget-v2}): the semantic relearn guard (Review Focus 3). The exact-text veto
 * only stops the same sentence; this keeps the embedding of every forgotten text (the serving generation) and answers
 * whether a new memory is a paraphrase of one — cosine at or above {@code forget-veto-similarity}. Fail-open both ways:
 * a failed embedding stores nothing and matches nothing (the exact-text veto still holds).
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ForgetVetoVectors {

    /**
     * People facts are stored without a yes, so a hit there has no „ask him” outcome: a lower veto would silently drop
     * his correction, a guard would let a forgotten detail back. They keep at least the value they were tuned to (4.5).
     */
    private static final double PERSON_VETO_FLOOR = 0.88;

    private final EmbeddingPort embeddingPort;
    private final ForgetPropagationQuery query;
    private final MemoryPlatformProperties platform;
    private final AtlasMemoryProperties atlas;
    private final LlmCallContextHolder llmCallContextHolder;

    /** Embeds the {@code fact_text} vetoes of {@code texts} that have no vector of the serving generation yet. */
    public int embed(UUID userId, List<String> texts) {
        if (!atlas.forgetV2() || texts.isEmpty()) {
            return 0;
        }
        List<String> distinct = texts.stream().filter(t -> t != null && !t.isBlank())
                .map(MemoryForgetVetoEntity::factTextVetoKey).distinct().toList();
        if (distinct.isEmpty()) {
            return 0;
        }
        List<float[]> vectors = embedded(distinct);
        int stored = 0;
        for (int i = 0; i < distinct.size(); i++) {
            if (query.storeVetoVector(userId, distinct.get(i), vectors.get(i), platform.servingEmbeddingVersion())) {
                stored++;
            }
        }
        return stored;
    }

    /** Whether {@code text} restates something this user made Boop forget. Never throws; an outage says no. */
    public boolean relearns(UUID userId, String text) {
        return check(userId, text) == Check.RESTATES;
    }

    /** {@link #relearns} for a detail about a person ({@link #PERSON_VETO_FLOOR}). */
    public boolean relearnsAboutPerson(UUID userId, String text) {
        return check(userId, text, Math.max(atlas.forgetVetoSimilarity(), PERSON_VETO_FLOOR), false) == Check.RESTATES;
    }

    /**
     * What {@link #check} found: a restatement (at or above {@code forget-veto-similarity}), close to a forgotten fact
     * ({@code veto-near-similarity}: kept, but never learned without a yes), none, or could not tell
     * (the embedding call failed).
     */
    public enum Check { RESTATES, NEAR, CLEAR, UNKNOWN }

    /**
     * Atlas 2.3: {@link #relearns} with the outage told apart — auto-learning must not act on a check that never ran
     * (a paraphrase of a forgotten fact would come back without a yes). Never throws.
     */
    public Check check(UUID userId, String text) {
        return check(userId, text, atlas.forgetVetoSimilarity(), false);
    }

    /**
     * Atlas 4.5: {@link #check} for something the owner just said. A false hit there loses his new statement, and a
     * correction („actually X, not Y”) sits as close to the old fact as a rewording does — so with
     * {@code veto-conflict-guard} a hit whose numbers or negation differ from every matching forgotten text is only
     * NEAR: a proposal waits for his yes, and like any other near message this one stays recallable. Texts Atlas
     * derives itself keep the plain {@link #check}: there a miss would bring the forgotten thing back.
     */
    public Check checkSaid(UUID userId, String text) {
        return check(userId, text, atlas.forgetVetoSimilarity(), atlas.vetoConflictGuard());
    }

    /**
     * mezo-r36n9.485.24: the forgotten texts (veto keys) {@code text} restates — what an explicit „jegyezd meg” takes back.
     * Word for word always; by meaning as {@link #checkSaid} does, so a text that differs in number or negation stays
     * forgotten. An embedding outage throws: the caller decides.
     */
    public List<String> restated(UUID userId, String text) {
        String key = MemoryForgetVetoEntity.factTextVetoKey(text);
        String version = platform.servingEmbeddingVersion();
        java.util.Set<String> keys = new java.util.LinkedHashSet<>(List.of(key));
        if (query.hasVetoVectors(userId, version)) {
            float[] vector = embeddingPort.embedDocuments(List.of(key)).getFirst();
            query.vetoTextsAtLeast(userId, vector, version, atlas.forgetVetoSimilarity()).stream()
                    .filter(f -> !atlas.vetoConflictGuard() || !FactNeighbourLookup.saidDiffers(text, f))
                    .forEach(keys::add);
        }
        return List.copyOf(keys);
    }

    private Check check(UUID userId, String text, double veto, boolean conflictGuard) {
        if (!atlas.forgetV2() || text == null || text.isBlank()) {
            return Check.CLEAR;
        }
        try {
            String version = platform.servingEmbeddingVersion();
            if (!query.hasVetoVectors(userId, version)) {
                return Check.CLEAR; // no forgotten vectors: no embedding call at all
            }
            float[] vector = embedded(List.of(MemoryForgetVetoEntity.factTextVetoKey(text))).getFirst();
            double similarity = query.maxVetoSimilarity(userId, vector, version);
            if (similarity >= veto) {
                return conflictGuard && query.vetoTextsAtLeast(userId, vector, version, veto)
                        .stream().allMatch(forgotten -> FactNeighbourLookup.saidDiffers(text, forgotten))
                        ? Check.NEAR : Check.RESTATES;
            }
            return similarity >= atlas.vetoNearSimilarity() ? Check.NEAR : Check.CLEAR;
        } catch (RuntimeException e) {
            log.warn("Forget relearn check failed for user {} — allowed (exact-text veto still applies)", userId, e);
            return Check.UNKNOWN;
        }
    }

    private List<float[]> embedded(List<String> texts) {
        return llmCallContextHolder.runWith(LlmCallContext.of(AiFeature.MEMORY_EMBEDDING, "forget_check"),
                () -> embeddingPort.embedDocuments(texts));
    }
}
