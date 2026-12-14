package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import java.math.BigDecimal;

/**
 * The paid run's hard cap (owner decision d-2026-12-14-fizetos-meres-3x): before every model-backed item the run
 * compares the money already logged with the cap and stops starting new items once it is reached.
 */
final class AtlasLiveBudget {

    static final BigDecimal DEFAULT_CAP_USD = new BigDecimal("3.00");

    private AtlasLiveBudget() {
    }

    static BigDecimal cap() {
        String raw = System.getProperty("atlas.eval.budget-usd");
        BigDecimal requested = raw == null || raw.isBlank() ? DEFAULT_CAP_USD : new BigDecimal(raw.trim());
        return requested.min(DEFAULT_CAP_USD);
    }

    /** True when {@code spent} has reached {@code cap}: no new paid item may start. */
    static boolean exhausted(BigDecimal spent, BigDecimal cap) {
        return spent != null && spent.compareTo(cap) >= 0;
    }
}
