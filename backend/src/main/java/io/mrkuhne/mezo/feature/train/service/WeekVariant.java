package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;

/**
 * Which weekly plan a date uses in a block that alternates two of them (A–B weeks, mezo-r36n9.593, spec 2026-12-30
 * §3). Odd block weeks are A, even ones B, from the one week number ({@link MesoWeeks}); the light week closes full
 * rounds, so its number is odd and it takes A's days. A row without a letter stands in every week, which is every row
 * of a one-week block. The only class that compares letters: readers ask for the rows of a date or a week. Pure.
 */
public final class WeekVariant {

    public static final String A = "A";
    public static final String B = "B";

    private WeekVariant() {}

    /** The letter of the block week that holds {@code date}; before the start it is the first week's. */
    public static String of(LocalDate startDate, LocalDate date, int weeks) {
        return ofWeek(MesoWeeks.weekOf(startDate, date, weeks));
    }

    /** The letter of a 1-based block week. */
    public static String ofWeek(int week) {
        return week % 2 == 0 ? B : A;
    }

    /** True when any of these template days belongs to one of the two weeks only. */
    public static boolean alternates(Collection<WorkoutSessionEntity> rows) {
        return rows.stream().anyMatch(r -> r.getWeekVariant() != null);
    }

    /** True when a day with this letter stands in a week with that one; a day or a week without a letter: always. */
    static boolean standsIn(String day, String week) {
        return day == null || week == null || day.equals(week);
    }

    /** The rows that count in a week with this letter: its own ones and every row without a letter, in order. */
    public static List<WorkoutSessionEntity> rowsFor(List<WorkoutSessionEntity> rows, String variant) {
        return rows.stream().filter(r -> standsIn(r.getWeekVariant(), variant)).toList();
    }
}
