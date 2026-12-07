package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.boop.config.BoopProperties;

/**
 * The Terhelés daily score (Boop világos újrahúzás S2, mezo-r36n9.288.2) — pure, no Spring. Formula and band are
 * product calls in spec {@code 2026-12-07-boop-vilagos-ujrahuzas-design.md} §10 and {@code docs/features/boop-ios.md}.
 *
 * <p>Load units (TE): each training session once, {@code RPE × minutes} (no effort value: gym 7, sport 6, an
 * unmatched Health workout 5), plus movement {@code steps / 1000 × 20} (no steps: {@code activeKcal × 0.6}).
 * Score {@code = round(100 × ln(1 + TE/curve) / ln(1 + full/curve))} — logarithmic, never capped. No steps, no
 * active energy and no session → null ("nincs adat"), never a fake 0. The daily target band comes from Regeneráció
 * (forma); unknown forma → no band ("learning"); an active kímélő mód caps the band at 0–20 %.
 */
public class BoopTerheles {

    /** {@code state}: nodata (score null), learning (no band), under / in / over against the band. */
    public record Terheles(Integer score, Integer targetMin, Integer targetMax, String state) {}

    static final double GYM_DEFAULT_RPE = 7;
    static final double SPORT_DEFAULT_RPE = 6;
    static final double HEALTH_DEFAULT_RPE = 5;
    static final double UNITS_PER_1000_STEPS = 20;
    static final double UNITS_PER_ACTIVE_KCAL = 0.6;

    private final double fullUnits;
    private final double curveUnits;

    public BoopTerheles(int fullUnits, int curveUnits) {
        this.fullUnits = fullUnits;
        this.curveUnits = curveUnits;
    }

    public BoopTerheles(BoopProperties props) {
        this(props.terhelesFullUnits(), props.terhelesCurveUnits());
    }

    public Terheles compute(BoopDay d, Integer forma) {
        Integer score = score(d);
        int[] band = band(forma, d.recovery() != null);
        Integer min = band == null ? null : band[0];
        Integer max = band == null ? null : band[1];
        String state = score == null ? "nodata"
            : band == null ? "learning"
            : score < min ? "under" : score > max ? "over" : "in";
        return new Terheles(score, min, max, state);
    }

    /** Load units of the day, or null when nothing at all is known about it. */
    Double units(BoopDay d) {
        boolean known = d.steps() != null || d.activeKcal() != null || !d.todayLoad().isEmpty();
        if (!known) {
            return null;
        }
        double units = 0;
        for (BoopDay.LoadItem i : d.todayLoad()) {
            units += Math.max(0, i.minutes()) * (i.rpe() != null ? i.rpe() : defaultRpe(i.kind()));
        }
        if (d.steps() != null) {
            units += Math.max(0, d.steps()) / 1000.0 * UNITS_PER_1000_STEPS;
        } else if (d.activeKcal() != null) {
            units += Math.max(0, d.activeKcal()) * UNITS_PER_ACTIVE_KCAL;
        }
        return units;
    }

    private Integer score(BoopDay d) {
        Double units = units(d);
        if (units == null) {
            return null;
        }
        return (int) Math.round(100 * Math.log1p(units / curveUnits) / Math.log1p(fullUnits / curveUnits));
    }

    private static double defaultRpe(String kind) {
        return switch (kind == null ? "" : kind) {
            case "gym" -> GYM_DEFAULT_RPE;
            case "sport" -> SPORT_DEFAULT_RPE;
            default -> HEALTH_DEFAULT_RPE;
        };
    }

    /** {@code [min, max]} % from Regeneráció, or null while it is unknown. */
    static int[] band(Integer forma, boolean kimelo) {
        if (forma == null) {
            return null;
        }
        if (kimelo || forma < 35) {
            return new int[] {0, 20};
        }
        if (forma < 50) {
            return new int[] {15, 35};
        }
        if (forma < 70) {
            return new int[] {30, 55};
        }
        if (forma < 85) {
            return new int[] {45, 75};
        }
        return new int[] {60, 90};
    }
}
