package io.mrkuhne.mezo.feature.companion.memory.entity;

import com.fasterxml.jackson.annotation.JsonInclude;
import java.util.Map;

/** Explainable persisted components of one fused retrieval score. */
public record ScoreBreakdownEnvelope(
        Map<String, Integer> retrieverRanks,
        Double rrf,
        Double pinnedBoost,
        Double sourceReliabilityBoost,
        Double temporalBoost,
        Double salienceBoost,
        Double recencyBoost,
        Double rerankerScore,
        Double finalScore,
        /** Atlas 4.2: absent on every row written without query-intent. */
        @JsonInclude(JsonInclude.Include.NON_NULL) Double topicBoost) {

    public ScoreBreakdownEnvelope(Map<String, Integer> retrieverRanks, Double rrf, Double pinnedBoost,
            Double sourceReliabilityBoost, Double temporalBoost, Double salienceBoost, Double recencyBoost,
            Double rerankerScore, Double finalScore) {
        this(retrieverRanks, rrf, pinnedBoost, sourceReliabilityBoost, temporalBoost, salienceBoost, recencyBoost,
                rerankerScore, finalScore, null);
    }

    public static ScoreBreakdownEnvelope empty() {
        return new ScoreBreakdownEnvelope(Map.of(), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, null, 0.0);
    }
}
