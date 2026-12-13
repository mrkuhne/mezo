package io.mrkuhne.mezo.feature.atlas.experiment;

import io.mrkuhne.mezo.feature.atlas.core.stats.AtlasStats;
import io.mrkuhne.mezo.feature.companion.reflection.service.EffectLinkCalculator;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Pure maths of an experiment result (no Spring, no clock): the group effect between the days before and the days
 * during, the magnitude bands (the pattern engine's {@link EffectLinkCalculator} thresholds), the outlier-trimmed
 * samples and the verdict rules. The pairwise Cliff's delta is computed here because
 * {@link EffectLinkCalculator#compute} gates on subject and complement sizes meant for 60-day windows and returns
 * nothing for a negligible effect, while an experiment needs the value at any size and must say "negligible" out loud.
 */
public final class ExperimentStats {

    public static final String RUNNING = "running";
    public static final String ABORTED = "aborted";
    public static final String NOT_FOLLOWED = "not_followed";
    public static final String INSUFFICIENT_DATA = "insufficient_data";
    public static final String SUPPORTED = "supported";
    public static final String NOT_SUPPORTED = "not_supported";
    public static final String NO_CHANGE = "no_change";
    public static final String INCONCLUSIVE = "inconclusive";

    private ExperimentStats() {
    }

    /** Cliff's delta of {@code during} against {@code baseline}: positive means the days during ran higher; null when a side is empty. */
    public static Double cliffsDelta(List<Double> during, List<Double> baseline) {
        if (during.isEmpty() || baseline.isEmpty()) {
            return null;
        }
        long wins = 0;
        long losses = 0;
        for (double a : during) {
            for (double b : baseline) {
                if (a > b) {
                    wins++;
                } else if (a < b) {
                    losses++;
                }
            }
        }
        return (double) (wins - losses) / ((double) during.size() * baseline.size());
    }

    /** negligible, small, medium or large, by the effect calculator's bands; {@code unknown} without a value. */
    public static String magnitude(Double delta, double negligible) {
        if (delta == null) {
            return "unknown";
        }
        double abs = Math.abs(delta);
        if (abs < negligible) {
            return "negligible";
        }
        return abs < EffectLinkCalculator.SMALL ? "small" : abs < EffectLinkCalculator.MEDIUM ? "medium" : "large";
    }

    /** The values with the Tukey outliers of the same sample removed (nothing removed below five values). */
    public static List<Double> withoutOutliers(List<Double> values) {
        Set<Double> out = new HashSet<>(AtlasStats.outliers(values));
        if (out.isEmpty()) {
            return values;
        }
        List<Double> kept = new ArrayList<>();
        values.forEach(v -> {
            if (!out.contains(v)) {
                kept.add(v);
            }
        });
        return kept;
    }

    /**
     * The verdict of the primary metric, decided by code. Order: running, aborted, not followed enough, too few days on
     * a side, no effect value, negligible effect, a mean difference that contradicts the effect (inconclusive), a
     * difference that could be chance (p-value not below {@code alpha}: inconclusive), then supported or not supported
     * by whether the primary metric moved the hypothesised way.
     */
    public static String verdict(boolean running, boolean aborted, double adherence, int nBaseline, int nDuring,
                                 Double delta, Double meanDifference, String expectedDirection, int minSideDays,
                                 double minAdherence, double negligibleDelta, double pValue, double alpha) {
        if (running) {
            return RUNNING;
        }
        if (aborted) {
            return ABORTED;
        }
        if (adherence < minAdherence) {
            return NOT_FOLLOWED;
        }
        if (nBaseline < minSideDays || nDuring < minSideDays) {
            return INSUFFICIENT_DATA;
        }
        if (delta == null) {
            return INCONCLUSIVE;
        }
        if (Math.abs(delta) < negligibleDelta) {
            return NO_CHANGE;
        }
        if (meanDifference != null && meanDifference != 0.0 && Math.signum(meanDifference) != Math.signum(delta)) {
            return INCONCLUSIVE;
        }
        if (!(pValue < alpha)) {
            return INCONCLUSIVE;
        }
        boolean up = delta > 0;
        boolean wantedUp = "up".equals(expectedDirection);
        return up == wantedUp ? SUPPORTED : NOT_SUPPORTED;
    }
}
