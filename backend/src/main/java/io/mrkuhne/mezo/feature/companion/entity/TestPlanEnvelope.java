package io.mrkuhne.mezo.feature.companion.entity;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * Reflexió S2 (bd mezo-eq85.2, spec 2026-09-06 §4.2): the FALSIFIABLE test behind a pattern row —
 * which two series, at what lag, in which direction, and the gates the evidence must clear. It is
 * the reason a hypothesis can be checked at all: the nightly pass re-runs exactly this test and
 * writes an {@code evidence} event with the outcome.
 *
 * <p>Deliberately a stored jsonb envelope rather than columns: the plan is one indivisible thing
 * (a plan with a swapped series is a DIFFERENT hypothesis, not an edited one), which is exactly
 * what {@link #key(TestPlanEnvelope)} encodes.
 */
public record TestPlanEnvelope(String seriesA, String seriesB, int lagDays, String expectedDirection,
                               int minN, int minGroupN, int windowDays) {

    public static final String DIRECTION_POSITIVE = "positive";
    public static final String DIRECTION_NEGATIVE = "negative";

    /** Identity string — case-insensitive on the series keys ({@code people:Anna} ≡ {@code people:anna}). */
    public String canonical() {
        return seriesA.toLowerCase(Locale.ROOT) + "|" + seriesB.toLowerCase(Locale.ROOT)
                + "|" + lagDays + "|" + expectedDirection;
    }

    /** Stable identity: rewording never changes it; a different test is a different hypothesis. */
    public static String key(TestPlanEnvelope plan) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256")
                    .digest(plan.canonical().getBytes(StandardCharsets.UTF_8));
            return "ref-" + HexFormat.of().formatHex(digest, 0, 4);
        } catch (Exception e) {
            // unreachable — SHA-256 is JDK-guaranteed; error_handling.md forbids raw runtime types
            throw new SystemRuntimeErrorException(SystemMessage.error("INTERNAL_ERROR").build());
        }
    }

    /** Does an observed r point the way the plan predicted? A zero r matches neither direction. */
    public boolean directionMatches(double r) {
        return DIRECTION_NEGATIVE.equals(expectedDirection) ? r < 0 : r > 0;
    }

    /**
     * mezo-r36n9.402: same-day pairs that are true BY CONSTRUCTION — parts of one sleep record
     * (duration = wake − bedtime), a series and the series derived from it, calories and the macros
     * they are computed from. Testing them always "confirms" and teaches nothing ("if you go to bed
     * later you wake up later"), so such a plan is never proposed and an open row with one is
     * retired by the nightly pass. Only lag 0: across days the same pair can be a real finding
     * (a late bedtime tonight vs tomorrow's wake-up is a habit, not arithmetic). Unordered.
     */
    private static final List<Set<String>> DEFINITIONAL_GROUPS = List.of(
            Set.of("bedtime-hour", "wakeup-hour", "sleep-duration-h", "sleep-awakenings"),
            Set.of("bedtime-hour", "bedtime-variability"),
            Set.of("combined-load-min", "sport-load-min", "gym-volume-kg", "acwr"),
            Set.of("combined-load-min", "sport-load-min", "gym-volume-kg", "training-monotony"),
            Set.of("habits-done", "daily-xp"),
            Set.of("weight-delta-kg", "weight-trend-pct-wk"),
            Set.of("daily-kcal", "daily-protein-g", "daily-carbs-g", "daily-fat-g",
                    "daily-sugar-g", "daily-fiber-g"));

    /** True when the pair is the same series, or a same-day pair that is true by construction. */
    public static boolean isTrivial(String seriesA, String seriesB, int lagDays) {
        if (seriesA == null || seriesB == null) return false;
        String a = seriesA.trim().toLowerCase(Locale.ROOT);
        String b = seriesB.trim().toLowerCase(Locale.ROOT);
        if (a.equals(b)) return true;
        if (lagDays != 0) return false;
        // sport minutes and gym volume are two different activities: not definitional of each other
        if (Set.of(a, b).equals(Set.of("sport-load-min", "gym-volume-kg"))) return false;
        return DEFINITIONAL_GROUPS.stream().anyMatch(g -> g.contains(a) && g.contains(b));
    }

    /** Static on purpose: an {@code isX()} instance getter would leak into the stored jsonb. */
    public static boolean isTrivial(TestPlanEnvelope plan) {
        return plan != null && isTrivial(plan.seriesA(), plan.seriesB(), plan.lagDays());
    }
}
