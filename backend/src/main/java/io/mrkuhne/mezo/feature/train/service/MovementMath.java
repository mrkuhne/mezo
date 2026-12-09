package io.mrkuhne.mezo.feature.train.service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Locale;
import java.util.Optional;

/**
 * The pure numbers of the „Aznapi mozgás” page (mezo-r36n9.326, spec 2026-12-09). Fixed, documented rules so the
 * owner can later override them; nothing here reads the database.
 *
 * <ul>
 *   <li>Heart zones: max HR = 220 − age; zones 1–5 start at 50/60/70/80/90 % of max HR.</li>
 *   <li>Cardio load (TRIMP, summary form): minutes × the zone of the average heart rate; the bar is full at 250.</li>
 *   <li>Effort: 10 − mean RIR of the working sets, clamped 5–10; the debrief's workload nudges it ±1 when more than
 *       half of the answers say „too much” (3) or „too little” (1); the score is clamped 1–10.</li>
 *   <li>Body-weight share of a rep: pull-up / chin-up / dip family 1.0 (the whole body moves), push-up 0.65 (the
 *       usual measured share of the body on the hands), any other body-weight exercise 0.5 (a deliberate middle).</li>
 *   <li>Muscular load ratio: the day's load ÷ the median of the recent training days; none under 4 days; the bar is
 *       full at twice the usual.</li>
 * </ul>
 */
public final class MovementMath {

    static final double[] ZONE_FLOORS = {0.50, 0.60, 0.70, 0.80, 0.90};
    private static final double TRIMP_FULL = 250.0;
    private static final int MIN_BASIS_DAYS = 4;
    private static final List<String> FULL_BODY = List.of("húzódzkodás", "tolódzkodás", "pull-up", "pullup", "chin", "dip");
    private static final List<String> PUSH_UP = List.of("fekvőtámasz", "push-up", "pushup");

    private MovementMath() {}

    public static int maxHr(int age) {
        return 220 - age;
    }

    /** 0 below 50 % of max HR, else 1..5; the share is taken in whole percents, as the watches show it. */
    public static int zone(int bpm, int maxHr) {
        double share = Math.round(bpm * 100.0 / maxHr) / 100.0;
        int zone = 0;
        for (int i = 0; i < ZONE_FLOORS.length; i++) {
            if (share >= ZONE_FLOORS[i]) {
                zone = i + 1;
            }
        }
        return zone;
    }

    public static int trimpFromAverage(int avgHr, int minutes, int maxHr) {
        return Math.max(0, minutes) * zone(avgHr, maxHr);
    }

    /**
     * Seconds per zone (index 0 = zone 1): each bucket starting inside the window counts its overlap with the window
     * in its bpm's zone; below zone 1 is not counted.
     */
    public static int[] zoneSeconds(List<DayMovementHealthPort.HeartPoint> points, Instant from, Instant to, int maxHr) {
        int[] out = new int[ZONE_FLOORS.length];
        for (DayMovementHealthPort.HeartPoint p : points) {
            if (p.at().isBefore(from) || p.at().isAfter(to)) {
                continue;
            }
            int zone = zone(p.bpm(), maxHr);
            Instant end = p.until().isAfter(to) ? to : p.until();
            long seconds = Math.max(0, java.time.Duration.between(p.at(), end).getSeconds());
            if (zone > 0) {
                out[zone - 1] += (int) seconds;
            }
        }
        return out;
    }

    /** Σ overlap minutes × zone over the window's buckets, the sample-based twin of {@link #trimpFromAverage}. */
    public static int trimpFromSamples(List<DayMovementHealthPort.HeartPoint> points, Instant from, Instant to, int maxHr) {
        int[] zones = zoneSeconds(points, from, to, maxHr);
        double sum = 0;
        for (int i = 0; i < zones.length; i++) {
            sum += zones[i] / 60.0 * (i + 1);
        }
        return (int) Math.round(sum);
    }

    public static double cardioLevel(int trimp) {
        return Math.min(1, trimp / TRIMP_FULL);
    }

    /** {@code 10 − mean RIR}, clamped 5–10; empty when no set carries a RIR. */
    public static Optional<Double> effortBase(Collection<Integer> rirs) {
        return rirs.stream().filter(java.util.Objects::nonNull).mapToInt(Integer::intValue).average()
            .stream().boxed().findFirst()
            .map(mean -> Math.max(5, Math.min(10, 10 - mean)));
    }

    public static Optional<Effort> effort(Collection<Integer> rirs, Collection<Integer> workloads) {
        List<Integer> answers = workloads.stream().filter(java.util.Objects::nonNull).toList();
        double mean = rirs.stream().filter(java.util.Objects::nonNull).mapToInt(Integer::intValue).average().orElse(0);
        return effortBase(rirs).map(base -> {
            long tooMuch = answers.stream().filter(w -> w == 3).count();
            long tooLittle = answers.stream().filter(w -> w == 1).count();
            int nudge = tooMuch * 2 > answers.size() ? 1 : tooLittle * 2 > answers.size() ? -1 : 0;
            int rounded = BigDecimal.valueOf(base).setScale(0, RoundingMode.HALF_UP).intValue();
            return new Effort(Math.max(1, Math.min(10, rounded + nudge)),
                BigDecimal.valueOf(mean).setScale(1, RoundingMode.HALF_UP).doubleValue(), nudge);
        });
    }

    public record Effort(int score, double meanRir, int nudge) {}

    /** True for the names whose rep moves (part of) the body: the pull-up/dip and push-up families. */
    public static boolean isBodyweightFamily(String exerciseName) {
        String n = lower(exerciseName);
        return FULL_BODY.stream().anyMatch(n::contains) || PUSH_UP.stream().anyMatch(n::contains);
    }

    public static double bodyweightShare(String exerciseName) {
        String n = lower(exerciseName);
        if (FULL_BODY.stream().anyMatch(n::contains)) {
            return 1.0;
        }
        return PUSH_UP.stream().anyMatch(n::contains) ? 0.65 : 0.5;
    }

    /** The day's load ÷ the median of the recent training days' loads; empty under 4 days or a zero median. */
    public static Optional<Double> loadRatio(long dayLoadKg, List<Long> recentTrainingDayLoads) {
        List<Long> sorted = recentTrainingDayLoads.stream().filter(l -> l != null && l > 0).sorted().toList();
        if (sorted.size() < MIN_BASIS_DAYS) {
            return Optional.empty();
        }
        int mid = sorted.size() / 2;
        double median = sorted.size() % 2 == 1 ? sorted.get(mid) : (sorted.get(mid - 1) + sorted.get(mid)) / 2.0;
        return Optional.of(BigDecimal.valueOf(dayLoadKg / median).setScale(2, RoundingMode.HALF_UP).doubleValue());
    }

    public static double loadLevel(double ratio) {
        return Math.min(1, ratio / 2);
    }

    private static String lower(String s) {
        return s == null ? "" : s.toLowerCase(Locale.ROOT);
    }
}
