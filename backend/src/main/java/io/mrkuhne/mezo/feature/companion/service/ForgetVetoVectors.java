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

    /** Whether {@code text} restates something this user made Boop forget. Never throws. */
    public boolean relearns(UUID userId, String text) {
        if (!atlas.forgetV2() || text == null || text.isBlank()) {
            return false;
        }
        try {
            String version = platform.servingEmbeddingVersion();
            if (!query.hasVetoVectors(userId, version)) {
                return false; // no forgotten vectors: no embedding call at all
            }
            float[] vector = embeddingPort.embedDocuments(List.of(MemoryForgetVetoEntity.factTextVetoKey(text))).getFirst();
            return query.maxVetoSimilarity(userId, vector, version) >= atlas.forgetVetoSimilarity();
        } catch (RuntimeException e) {
            log.warn("Forget relearn check failed for user {} — allowed (exact-text veto still applies)", userId, e);
            return false;
        }
    }
}
