package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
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

    private final EmbeddingPort embeddingPort;
    private final ForgetPropagationQuery query;
    private final MemoryPlatformProperties platform;
    private final AtlasMemoryProperties atlas;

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
        List<float[]> vectors = embeddingPort.embedDocuments(distinct);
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
        return check(userId, text, false);
    }

    /**
     * Atlas 4.5: {@link #check} for something the owner just said. A false hit there loses his new statement, and a
     * correction („actually X, not Y”) sits as close to the old fact as a rewording does — so with
     * {@code veto-conflict-guard} a hit whose numbers or negation differ from the forgotten text is only NEAR. Texts
     * Atlas derives itself keep the plain {@link #check}: there a miss would bring the forgotten thing back.
     */
    public Check checkSaid(UUID userId, String text) {
        return check(userId, text, atlas.vetoConflictGuard());
    }

    private Check check(UUID userId, String text, boolean conflictGuard) {
        if (!atlas.forgetV2() || text == null || text.isBlank()) {
            return Check.CLEAR;
        }
        try {
            String version = platform.servingEmbeddingVersion();
            if (!query.hasVetoVectors(userId, version)) {
                return Check.CLEAR; // no forgotten vectors: no embedding call at all
            }
            float[] vector = embeddingPort.embedDocuments(List.of(MemoryForgetVetoEntity.factTextVetoKey(text))).getFirst();
            double similarity = query.maxVetoSimilarity(userId, vector, version);
            if (similarity >= atlas.forgetVetoSimilarity()) {
                return conflictGuard && query.vetoTextsAtLeast(userId, vector, version, atlas.forgetVetoSimilarity())
                        .stream().allMatch(forgotten -> FactNeighbourLookup.conflictCue(text, forgotten))
                        ? Check.NEAR : Check.RESTATES;
            }
            return similarity >= atlas.vetoNearSimilarity() ? Check.NEAR : Check.CLEAR;
        } catch (RuntimeException e) {
            log.warn("Forget relearn check failed for user {} — allowed (exact-text veto still applies)", userId, e);
            return Check.UNKNOWN;
        }
    }
}
