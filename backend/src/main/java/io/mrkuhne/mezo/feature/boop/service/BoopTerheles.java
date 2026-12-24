package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.common.wait.Waiting;
import io.mrkuhne.mezo.feature.boop.config.BoopProperties;
import io.mrkuhne.mezo.feature.train.service.SessionLoad;
import java.util.List;

/**
 * The Terhelés daily score (mezo-r36n9.288.2, personal since mezo-r36n9.288.20) — pure, no Spring. The formula is a
 * product call in spec {@code 2026-12-12-boop-terheles-szemelyes-design.md}, described in
 * {@code docs/features/boop-ios.md} §Formulas.
 *
 * <p>Load units (TE) of a day: every training session once ({@link SessionLoad} — gym by its working sets, sport by
 * its minutes and effort) plus movement ({@code steps / 1000 × 20}), which alone never reads above
 * {@value #MOVEMENT_MAX_PERCENT} %. Score {@code = round(100 × ln(1 + TE/curve) / ln(1 + full/curve))}, never capped;
 * nothing known about the day → null, never a fake 0. {@code full} (100 %) is the owner's own hard day over the last
 * 28 days, or the common {@code mezo.boop.terheles-full-units} under {@value #MIN_TRAINING_DAYS} training days. The
 * target band comes from Regeneráció (forma); unknown forma → no band ("learning"); kímélő mód caps it at 0–20 %.
 */
public class BoopTerheles {

    /** {@code state}: nodata (score null), learning (no band), under / in / over against the band. {@code personal}:
     *  100 % is the owner's own hard day. {@code week} is null while the last four weeks are too thin to compare. */
    public record Terheles(Integer score, Integer targetMin, Integer targetMax, String state, boolean personal,
                           Week week, Waiting weekWait) {
        public Terheles(Integer score, Integer targetMin, Integer targetMax, String state) {
            this(score, targetMin, targetMax, state, false, null, null);
        }

        /** Without the waiting counts ({@code weekWait}: what the weekly comparison still needs while it is null). */
        public Terheles(Integer score, Integer targetMin, Integer targetMax, String state, boolean personal, Week week) {
            this(score, targetMin, targetMax, state, personal, week, null);
        }
    }

    /** The last 7 days (today included) against the average week of the 28 days before them: {@code percent} of it,
     *  {@code state} less / usual / more. Descriptive only, never an injury forecast. */
    public record Week(int percent, String state) {}

    static final double UNITS_PER_1000_STEPS = 20;
    static final double UNITS_PER_ACTIVE_KCAL = 0.6;
    static final int MOVEMENT_MAX_PERCENT = 25;

    static final int BASIS_DAYS = 28;
    static final int WEEK_DAYS = 7;
    static final int MIN_TRAINING_DAYS = 6;
    /** 100 % is clearly harder than a typical training day, even when every training day is alike. */
    static final double HARD_OVER_TYPICAL = 1.75;
    static final double HARD_PERCENTILE = 0.9;
    /** The personal 100 % stays within half and double of the common one (a thin or an extreme month). */
    static final double FULL_MIN_SHARE = 0.5;
    static final double FULL_MAX_SHARE = 2;

    static final double WEEK_LESS_BELOW = 0.8;
    static final double WEEK_MORE_ABOVE = 1.3;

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
        Double personal = personalFull(d.loadHistory());
        Integer score = score(d, personal == null ? fullUnits : personal);
        int[] band = band(forma, d.recovery() != null);
        Integer min = band == null ? null : band[0];
        Integer max = band == null ? null : band[1];
        String state = score == null ? "nodata"
            : band == null ? "learning"
            : score < min ? "under" : score > max ? "over" : "in";
        Week week = week(d);
        return new Terheles(score, min, max, state, personal != null, week, weekWait(d, week));
    }

    /** Load units of the day on the owner's scale, or null when nothing at all is known about it. */
    Double units(BoopDay d) {
        Double personal = personalFull(d.loadHistory());
        return units(d.todayLoad(), d.steps(), d.activeKcal(), personal == null ? fullUnits : personal);
    }

    /** Yesterday's % on the same curve and the same personal 100 % as {@link #compute}; null when it is unknown. */
    public Integer yesterdayPercent(BoopDay d) {
        Double personal = personalFull(d.loadHistory());
        return percent(yesterdayUnits(d), personal == null ? fullUnits : personal);
    }

    /** Yesterday's load units for Regeneráció (mezo-r36n9.288.21); null when yesterday is unknown. */
    public Double yesterdayUnits(BoopDay d) {
        if (d.loadHistory().isEmpty()) {
            return null;
        }
        Double personal = personalFull(d.loadHistory());
        return units(d.loadHistory().getLast(), personal == null ? fullUnits : personal);
    }

    private Double units(BoopDay.DayLoad day, double full) {
        return units(day.items(), day.steps(), day.activeKcal(), full);
    }

    private Double units(List<BoopDay.LoadItem> items, Integer steps, Integer activeKcal, double full) {
        double training = training(items);
        double walks = items.stream().filter(BoopTerheles::walk).mapToDouble(BoopTerheles::sessionUnits).sum();
        if (steps == null && activeKcal == null && training == 0 && walks == 0) {
            return null; // also a lone session of unknown length: nothing measured is not a 0 % day
        }
        double movement = 0;
        if (steps != null) {
            movement = Math.max(0, steps) / 1000.0 * UNITS_PER_1000_STEPS;
        } else if (walks > 0) {
            movement = walks;
        } else if (activeKcal != null && training == 0) {
            // only without a session: the day's kcal may be the workout's own (BurnedEnergy), already counted
            movement = Math.max(0, activeKcal) * UNITS_PER_ACTIVE_KCAL;
        }
        double movementMax = curveUnits * Math.expm1(MOVEMENT_MAX_PERCENT / 100.0 * Math.log1p(full / curveUnits));
        return training + Math.min(movementMax, movement);
    }

    private static double training(List<BoopDay.LoadItem> items) {
        return items.stream().filter(i -> !walk(i)).mapToDouble(BoopTerheles::sessionUnits).sum();
    }

    private static double sessionUnits(BoopDay.LoadItem i) {
        return SessionLoad.units(kind(i.kind()), i.minutes(), i.rpe(), i.sets(), i.kcal());
    }

    /** A recorded walk is movement, not training: its steps already count, and it stays under the movement cap. */
    private static boolean walk(BoopDay.LoadItem i) {
        return "walk".equals(i.kind());
    }

    private Integer score(BoopDay d, double full) {
        return percent(units(d.todayLoad(), d.steps(), d.activeKcal(), full), full);
    }

    private Integer percent(Double units, double full) {
        return units == null ? null
            : (int) Math.round(100 * Math.log1p(units / curveUnits) / Math.log1p(full / curveUnits));
    }

    /** The owner's 100 % in units, from the training days among the last 28 before today; null when they are few. */
    private Double personalFull(List<BoopDay.DayLoad> history) {
        List<Double> days = trainingDays(history.subList(Math.max(0, history.size() - BASIS_DAYS), history.size()));
        if (days.size() < MIN_TRAINING_DAYS) {
            return null;
        }
        int n = days.size();
        double hard = days.get((int) Math.ceil(HARD_PERCENTILE * n) - 1);
        double typical = n % 2 == 1 ? days.get(n / 2) : (days.get(n / 2 - 1) + days.get(n / 2)) / 2;
        return Math.clamp(Math.max(hard, HARD_OVER_TYPICAL * typical), fullUnits * FULL_MIN_SHARE,
            fullUnits * FULL_MAX_SHARE);
    }

    /** Training units of the days that had a session, ascending. */
    private static List<Double> trainingDays(List<BoopDay.DayLoad> days) {
        return days.stream().map(d -> training(d.items())).filter(u -> u > 0).sorted().toList();
    }

    /**
     * What the weekly comparison still waits for (mezo-r36n9.526): training days among the 28 before the last week,
     * of the {@value #MIN_TRAINING_DAYS} it needs. Null when the comparison exists. A history that holds enough
     * training days but does not reach back to the basis' first week still waits, one short of the target.
     */
    Waiting weekWait(BoopDay d, Week week) {
        if (week != null) {
            return null;
        }
        List<BoopDay.DayLoad> h = d.loadHistory();
        int recentFrom = Math.max(0, h.size() - (WEEK_DAYS - 1));
        int have = trainingDays(h.subList(Math.max(0, recentFrom - BASIS_DAYS), recentFrom)).size();
        return Waiting.collecting(Waiting.count(Math.min(have, MIN_TRAINING_DAYS - 1), MIN_TRAINING_DAYS,
            Waiting.Unit.TRAINING_DAY));
    }

    private Week week(BoopDay d) {
        List<BoopDay.DayLoad> h = d.loadHistory();
        int recentFrom = h.size() - (WEEK_DAYS - 1);
        if (recentFrom < BASIS_DAYS) {
            return null;
        }
        List<BoopDay.DayLoad> basis = h.subList(recentFrom - BASIS_DAYS, recentFrom);
        // data must reach back to the basis' first week, else a fresh start reads as a heavy week
        boolean reachesBack = basis.subList(0, WEEK_DAYS).stream().anyMatch(x -> units(x, fullUnits) != null);
        if (!reachesBack || trainingDays(basis).size() < MIN_TRAINING_DAYS) {
            return null;
        }
        double usual = sum(basis) * WEEK_DAYS / BASIS_DAYS;
        Double today = units(d.todayLoad(), d.steps(), d.activeKcal(), fullUnits);
        double ratio = (sum(h.subList(recentFrom, h.size())) + (today == null ? 0 : today)) / usual;
        return new Week((int) Math.round(100 * ratio),
            ratio < WEEK_LESS_BELOW ? "less" : ratio > WEEK_MORE_ABOVE ? "more" : "usual");
    }

    /** On the common scale, so both sides of the weekly comparison cap movement alike. */
    private double sum(List<BoopDay.DayLoad> days) {
        return days.stream().map(x -> units(x, fullUnits)).filter(java.util.Objects::nonNull)
            .mapToDouble(Double::doubleValue).sum();
    }

    private static SessionLoad.Kind kind(String kind) {
        return switch (kind == null ? "" : kind) {
            case "gym" -> SessionLoad.Kind.GYM;
            case "sport" -> SessionLoad.Kind.SPORT;
            case "strength" -> SessionLoad.Kind.HEALTH_STRENGTH;
            default -> SessionLoad.Kind.HEALTH;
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
