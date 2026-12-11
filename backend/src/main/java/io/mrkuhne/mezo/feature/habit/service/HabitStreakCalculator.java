package io.mrkuhne.mezo.feature.habit.service;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * The forgiving streak of one chain (spec {@code 2026-12-11-boop-szokasok-design.md} §4.2), pure.
 *
 * <p>A COUNTED day adds one. One MISSED day per rolling 7 days is forgiven: the run holds but gains nothing. A miss
 * within 6 days of the last forgiven one ends the run. SKIPPED days (paused chain, kímélő day) neither count nor
 * break. Today never breaks the run: until it is COUNTED it is still open.
 */
public final class HabitStreakCalculator {

    public enum Kind { COUNTED, MISSED, SKIPPED }

    public enum WeekState { DONE, MISSED, FORGIVEN, SKIPPED, AHEAD }

    public record DayOutcome(LocalDate date, Kind kind) { }

    public record Result(int streakDays, int bestStreakDays, boolean forgivenThisWeek, LocalDate lastCountedDate,
                         Map<LocalDate, WeekState> states) { }

    private static final int FORGIVE_WINDOW_DAYS = 6;

    private HabitStreakCalculator() { }

    public static Result compute(List<DayOutcome> oldestFirst, LocalDate today) {
        int run = 0;
        int best = 0;
        LocalDate forgiven = null;
        LocalDate lastCounted = null;
        Map<LocalDate, WeekState> states = new HashMap<>();
        for (DayOutcome d : oldestFirst) {
            if (d.date().isAfter(today)) {
                continue;
            }
            switch (d.kind()) {
                case COUNTED -> {
                    run++;
                    best = Math.max(best, run);
                    lastCounted = d.date();
                    states.put(d.date(), WeekState.DONE);
                }
                case SKIPPED -> states.put(d.date(), WeekState.SKIPPED);
                case MISSED -> {
                    if (d.date().equals(today)) {
                        states.put(d.date(), WeekState.AHEAD);
                    } else if (run > 0 && (forgiven == null
                        || ChronoUnit.DAYS.between(forgiven, d.date()) > FORGIVE_WINDOW_DAYS)) {
                        forgiven = d.date();
                        states.put(d.date(), WeekState.FORGIVEN);
                    } else {
                        run = 0;
                        forgiven = null;
                        states.put(d.date(), WeekState.MISSED);
                    }
                }
                default -> throw new IllegalStateException();
            }
        }
        boolean forgivenNow = run > 0 && forgiven != null
            && ChronoUnit.DAYS.between(forgiven, today) <= FORGIVE_WINDOW_DAYS;
        return new Result(run, best, forgivenNow, lastCounted, states);
    }
}
