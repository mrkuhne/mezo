package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.boop.config.BoopProperties;
import java.time.LocalTime;

/**
 * The five Boop scores of a day (Boop S3, mezo-r36n9.7) — pure, no Spring. Formulas are product
 * calls documented in {@code docs/features/boop-ios.md}. The sleep formula mirrors
 * {@code DayEvaluationEngine#sleepDim} (private there): duration vs target 0.7 + quality
 * ((q-1)/9) 0.3; without a quality the duration ratio alone.
 */
public class BoopScores {

    private static final double MIN_FUEL_SHARE = 0.05;
    private static final LocalTime FUEL_FROM = LocalTime.of(7, 0);
    private static final LocalTime FUEL_TO = LocalTime.of(21, 0);

    /**
     * {@code state}: good (>=70), okay (50-69), tired (<50) or learning (forma unknown; the old word stays on the
     * wire, the {@code regeneracio} block says ok / estimate / nodata). {@code forma} and {@code pulzus} come from
     * {@code regeneracio} (mezo-r36n9.288.21). {@code terheles} and {@code regeneracio} are never null from
     * {@link #compute}; their own fields carry "no data".
     */
    public record Scores(Integer forma, Integer alvas, Integer mozgas, Integer fuel, Integer pulzus,
                         Integer pulzusBpm, String state, BoopTerheles.Terheles terheles,
                         BoopRegeneracio.Result regeneracio) {

        /** Without the Regeneráció breakdown. */
        public Scores(Integer forma, Integer alvas, Integer mozgas, Integer fuel, Integer pulzus, Integer pulzusBpm,
                      String state, BoopTerheles.Terheles terheles) {
            this(forma, alvas, mozgas, fuel, pulzus, pulzusBpm, state, terheles, null);
        }

        /** Without a Terhelés score. */
        public Scores(Integer forma, Integer alvas, Integer mozgas, Integer fuel, Integer pulzus, Integer pulzusBpm,
                      String state) {
            this(forma, alvas, mozgas, fuel, pulzus, pulzusBpm, state, null);
        }
    }

    /** Default curve of {@code mezo.boop.terheles-*} for the property-less constructors. */
    private static final int TERHELES_FULL_UNITS = 1200;
    private static final int TERHELES_CURVE_UNITS = 300;

    private final int stepsGoal;
    private final BoopTerheles terheles;
    private final BoopRegeneracio regeneracio = new BoopRegeneracio();

    public BoopScores(int stepsGoal) {
        this(stepsGoal, new BoopTerheles(TERHELES_FULL_UNITS, TERHELES_CURVE_UNITS));
    }

    private BoopScores(int stepsGoal, BoopTerheles terheles) {
        this.stepsGoal = stepsGoal;
        this.terheles = terheles;
    }

    public BoopScores(BoopProperties props) {
        this(props.stepsGoal(), new BoopTerheles(props));
    }

    public Scores compute(BoopDay d, LocalTime now) {
        Integer alvas = alvas(d);
        // No wearable day (steps null) = no score, never a fake 0; a non-positive goal is a
        // misconfiguration: no score rather than a divide-by-zero 100.
        Integer mozgas = d.steps() == null || stepsGoal <= 0 ? null
            : clamp(Math.round(d.steps() * 100.0 / stepsGoal));
        Integer fuel = fuel(d, now);

        BoopRegeneracio.Result regen = regeneracio.compute(d, terheles.yesterdayPercent(d));
        Integer forma = regen.score();
        return new Scores(forma, alvas, mozgas, fuel, regen.pulzus(), d.restingHr(), stateOf(forma),
            terheles.compute(d, forma), regen);
    }

    /** Today's load against the band of a given Regeneráció — a past day's band follows its stored score. */
    public BoopTerheles.Terheles terheles(BoopDay d, Integer forma) {
        return terheles.compute(d, forma);
    }

    static String stateOf(Integer forma) {
        return forma == null ? "learning" : forma >= 70 ? "good" : forma >= 50 ? "okay" : "tired";
    }

    private static Integer alvas(BoopDay d) {
        if (d.sleep() == null || d.sleepTargetMin() <= 0) return null;
        double ratio = Math.min(1.0, d.sleep().totalMin() / (double) d.sleepTargetMin());
        Integer q = d.sleep().quality();
        double v = q == null ? ratio : 0.7 * ratio + 0.3 * Math.max(0, Math.min(1, (q - 1) / 9.0));
        return clamp(Math.round(v * 100));
    }

    private static Integer fuel(BoopDay d, LocalTime now) {
        if (!now.isAfter(FUEL_FROM) || d.kcalTarget() <= 0) return null;
        double span = java.time.Duration.between(FUEL_FROM, FUEL_TO).toMinutes();
        double elapsed = java.time.Duration.between(FUEL_FROM, now).toMinutes();
        double share = Math.min(1.0, elapsed / span);
        // Too early to judge: just past 07:00 the expected share is ~0 and any breakfast would read
        // as 100 %. Below 5 % of the 07:00-21:00 span (07:42) there is no fuel score yet.
        if (share < MIN_FUEL_SHARE) return null;
        return clamp(Math.round(d.kcalSoFar() / (d.kcalTarget() * share) * 100));
    }

    private static int clamp(long v) {
        return (int) Math.max(0, Math.min(100, v));
    }
}
