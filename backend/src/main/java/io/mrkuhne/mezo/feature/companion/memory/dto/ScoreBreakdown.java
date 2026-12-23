package io.mrkuhne.mezo.feature.companion.memory.dto;

/** Explainable deterministic components of one fused retrieval score. */
public record ScoreBreakdown(
        double rrf,
        double temporal,
        double salience,
        double sourceReliability,
        double pinned,
        double recency,
        double finalScore,
        /** Atlas 4.2 (query-intent): the memory's topic is the question's; 0 while the switch is off. */
        double topic) {

    public ScoreBreakdown(double rrf, double temporal, double salience, double sourceReliability, double pinned,
            double recency, double finalScore) {
        this(rrf, temporal, salience, sourceReliability, pinned, recency, finalScore, 0.0);
    }
}
