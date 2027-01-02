package io.mrkuhne.mezo.feature.train.service;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Predicate;

/**
 * Which exercises of one muscle group take a set more this week in a block that alternates two weeks (mezo-r36n9.593,
 * spec 2026-12-30 §3). A set belongs to the exercise, so it counts as often as its workout comes that week.
 * <ul>
 *   <li>Workouts of both weeks grow first, the ones of this week only get what is left of the group's step;</li>
 *   <li>one exercise grows at most once a week;</li>
 *   <li>the heavier of the two weeks has to stay under the ceiling;</li>
 *   <li>a workout that comes twice would never fit a step of one: the week's first raise may be bigger than the step.</li>
 * </ul>
 * The caps and the tie rules are {@link SetSlots}'. Shared by the weekly review and {@link VolumePath}. Pure.
 */
final class AlternatingRaises {

    /** One exercise of the group; {@code slotDay} tells its workout apart, {@code times} = how often it comes. */
    record Row(UUID id, int slotDay, int sets, int capExtra, int times, int otherTimes) {}

    /** {@code atCeiling}: nothing may grow because one of the two weeks is full (never a missing place). */
    record Raises(List<UUID> ids, boolean atCeiling) {}

    private AlternatingRaises() {}

    /** @param group every exercise of the group, those of the other week only included */
    static Raises pick(List<Row> group, int step, int top, int exerciseCap, int sessionCap) {
        List<Row> rows = new ArrayList<>(group);
        rows.sort(Comparator.comparingInt(Row::slotDay)); // the same order in both weeks
        List<UUID> raised = new ArrayList<>();
        int left = step;
        while (left > 0) {
            int here = total(rows, true);
            int there = total(rows, false);
            Set<UUID> done = new HashSet<>(raised);
            Predicate<Row> open = r -> r.times() > 0 && !done.contains(r.id()) && here + r.times() <= top
                && there + r.otherTimes() <= top;
            if (raised.isEmpty() && rows.stream().noneMatch(open)) {
                return new Raises(List.of(), true);
            }
            int room = left;
            Predicate<Row> fits = open.and(r -> r.times() <= room);
            Optional<UUID> pick = pick(rows, fits.and(r -> r.otherTimes() > 0), exerciseCap, sessionCap)
                .or(() -> pick(rows, fits, exerciseCap, sessionCap));
            if (pick.isEmpty() && raised.isEmpty()) {
                pick = pick(rows, open.and(r -> r.otherTimes() > 0), exerciseCap, sessionCap)
                    .or(() -> pick(rows, open, exerciseCap, sessionCap));
            }
            if (pick.isEmpty()) {
                break;
            }
            UUID id = pick.get();
            Row row = rows.stream().filter(r -> r.id().equals(id)).findFirst().orElseThrow();
            rows.set(rows.indexOf(row), new Row(id, row.slotDay(), row.sets() + 1, row.capExtra(), row.times(), row.otherTimes()));
            raised.add(id);
            left -= row.times();
        }
        return new Raises(List.copyOf(raised), false);
    }

    private static int total(List<Row> rows, boolean here) {
        return rows.stream().mapToInt(r -> r.sets() * (here ? r.times() : r.otherTimes())).sum();
    }

    private static Optional<UUID> pick(List<Row> rows, Predicate<Row> may, int exerciseCap, int sessionCap) {
        Set<UUID> allowed = new HashSet<>();
        rows.stream().filter(may).forEach(r -> allowed.add(r.id()));
        return SetSlots.pickUp(rows.stream().map(r -> SetSlots.Slot.of(r.id(), r.slotDay(), r.sets(), r.capExtra())).toList(),
            allowed::contains, exerciseCap, sessionCap);
    }
}
