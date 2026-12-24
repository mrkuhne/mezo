package io.mrkuhne.mezo.feature.wearable.service;

import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * One session that several devices recorded counts once (mezo-r36n9.526). A ring, a watch and the phone can each
 * write the same workout to Apple Health; summed, they inflate the day's burned energy and its load. Two rows belong
 * together when their overlap is at least half of the shorter one. From a group the best row is kept: a row not
 * written by a ring app first (the watch measures a workout better), then one that knows its energy, then the longer
 * one; a further row of the group stays only if no kept row covers it (two sessions under one long ring row).
 * Nothing is deleted or changed: every reader of a day's workouts passes its rows through here.
 */
public final class WorkoutOverlap {

    /** The ring apps, the same list the phone uses for sleep ({@code SleepNightBuilder.sourceRank}). */
    private static final Set<String> RING_APPS = Set.of("oura", "ultrahuman", "ringconn");

    private static final Comparator<WearableWorkoutEntity> BEST = Comparator
        .comparing((WearableWorkoutEntity w) -> !ring(w))
        .thenComparing(w -> w.getKcal() != null && w.getKcal() > 0)
        .thenComparing(WorkoutOverlap::seconds)
        // equal copies: the one with more energy (ids are random, they must not decide a figure)
        .thenComparing(w -> w.getKcal() == null ? 0 : w.getKcal())
        // stable for rows equal in everything: the lower id wins
        .thenComparing(w -> w.getId() == null ? "" : w.getId().toString(), Comparator.reverseOrder());

    private WorkoutOverlap() {
    }

    /** The rows without the copies a better row covers, in the input's order. */
    public static List<WearableWorkoutEntity> distinct(List<WearableWorkoutEntity> rows) {
        List<List<WearableWorkoutEntity>> groups = new ArrayList<>();
        for (WearableWorkoutEntity row : rows) {
            List<WearableWorkoutEntity> home = null;
            for (List<WearableWorkoutEntity> group : List.copyOf(groups)) {
                if (group.stream().noneMatch(member -> together(member, row))) {
                    continue;
                }
                if (home == null) {
                    home = group;
                } else {
                    // the row bridges two groups: they are one session
                    home.addAll(group);
                    groups.remove(group);
                }
            }
            if (home == null) {
                home = new ArrayList<>();
                groups.add(home);
            }
            home.add(row);
        }
        Set<WearableWorkoutEntity> kept = java.util.Collections.newSetFromMap(new java.util.IdentityHashMap<>());
        for (List<WearableWorkoutEntity> group : groups) {
            // best first; a row stays unless a better kept row already covers it. A long row that spans two separate
            // sessions links them into one group, and must not take the second session with it.
            List<WearableWorkoutEntity> ranked = new ArrayList<>(group);
            ranked.sort(BEST.reversed());
            List<WearableWorkoutEntity> survivors = new ArrayList<>();
            for (WearableWorkoutEntity row : ranked) {
                if (survivors.stream().noneMatch(better -> together(better, row))) {
                    survivors.add(row);
                }
            }
            kept.addAll(survivors);
        }
        return rows.stream().filter(kept::contains).toList();
    }

    private static boolean together(WearableWorkoutEntity a, WearableWorkoutEntity b) {
        if (a.getStartAt() == null || a.getEndAt() == null || b.getStartAt() == null || b.getEndAt() == null) {
            return false;
        }
        Instant start = a.getStartAt().isAfter(b.getStartAt()) ? a.getStartAt() : b.getStartAt();
        Instant end = a.getEndAt().isBefore(b.getEndAt()) ? a.getEndAt() : b.getEndAt();
        long overlap = Duration.between(start, end).getSeconds();
        long shorter = Math.min(seconds(a), seconds(b));
        return shorter > 0 && overlap * 2 >= shorter;
    }

    private static long seconds(WearableWorkoutEntity w) {
        return w.getStartAt() == null || w.getEndAt() == null ? 0
            : Math.max(0, Duration.between(w.getStartAt(), w.getEndAt()).getSeconds());
    }

    private static boolean ring(WearableWorkoutEntity w) {
        String bundle = w.getSourceBundle() == null ? "" : w.getSourceBundle().toLowerCase(Locale.ROOT);
        String name = w.getSourceName() == null ? "" : w.getSourceName().toLowerCase(Locale.ROOT);
        return RING_APPS.stream().anyMatch(app -> bundle.contains(app) || name.contains(app));
    }
}
