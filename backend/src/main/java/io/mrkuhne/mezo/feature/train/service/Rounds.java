package io.mrkuhne.mezo.feature.train.service;

import java.util.ArrayList;
import java.util.List;
import java.util.stream.IntStream;

/**
 * The length and the climb of a block that alternates an A and a B week (owner, 2026-12-31, mezo-r36n9.593): two, three
 * or four full rounds and then one light week, so 5, 7 or 9 weeks. Both weeks of a round share its phase — the first
 * round is the base for A and for B, the last one the peak for both. Pure; a one-week block never comes here.
 */
public final class Rounds {

    private static final int MIN_WEEKS = 5;
    private static final int MAX_WEEKS = 9;
    private static final String LIGHT = "Deload";

    private Rounds() {}

    /** Full rounds and one light week: 5, 7 or 9. */
    public static boolean allowed(int weeks) {
        return weeks >= MIN_WEEKS && weeks <= MAX_WEEKS && weeks % 2 == 1;
    }

    /** The 1-based round a loading week belongs to. */
    public static int of(int week) {
        return (week + 1) / 2;
    }

    /**
     * Whether a block with this curve and {@code started} weeks under way or done may become {@code weeks} long: never
     * shorter than what has started plus the light week, and once the light week runs the length is closed.
     */
    public static boolean canBe(int weeks, List<String> curve, int started) {
        if (!allowed(weeks)) {
            return false;
        }
        if (weeks == curve.size()) {
            return true;
        }
        boolean lightStarted = curve.stream().limit(started).anyMatch(LIGHT::equals);
        return !lightStarted && weeks > started;
    }

    /** The phase of every week; a round that has begun keeps the phase it began with ({@code old} = the curve so far). */
    public static List<String> curve(List<String> old, int weeks, int started) {
        int rounds = (weeks - 1) / 2;
        int kept = Math.min(rounds, of(started));
        List<String> out = new ArrayList<>(weeks);
        for (int r = 0; r < rounds; r++) {
            String phase = r < kept && 2 * r < old.size() ? old.get(2 * r)
                : r == 0 ? "MEV" : r == rounds - 1 ? "MRV" : "MAV";
            out.add(phase);
            out.add(phase);
        }
        out.add(LIGHT);
        return out;
    }

    /** Where a week stands on the block's climb: the {@code step}-th of {@code phases}. */
    public record Climb(int step, List<String> phases) {}

    /** A block that alternates two weeks climbs by rounds, its light week is the last step; every other block by weeks. */
    public static Climb climb(boolean alternates, int week, List<String> curve) {
        if (!alternates || curve == null) {
            return new Climb(week, curve);
        }
        return new Climb(of(week), IntStream.range(0, curve.size()).filter(i -> i % 2 == 0).mapToObj(curve::get).toList());
    }
}
