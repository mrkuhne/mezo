package io.mrkuhne.mezo.feature.proactive.service;

import java.time.DayOfWeek;
import java.time.LocalDate;

/** Day names for the proactive prompts: a bare ISO date made the model guess the weekday and "tegnap" (mezo-r36n9.573). */
final class FeedDays {

    private FeedDays() {
    }

    static String weekday(LocalDate date) {
        return switch (date.getDayOfWeek()) {
            case MONDAY -> "hétfő";
            case TUESDAY -> "kedd";
            case WEDNESDAY -> "szerda";
            case THURSDAY -> "csütörtök";
            case FRIDAY -> "péntek";
            case SATURDAY -> "szombat";
            case SUNDAY -> "vasárnap";
        };
    }

    /** „ma: 2026-12-02, szerda (a hét még tart); tegnap: 2026-12-01, kedd”. */
    static String header(LocalDate today) {
        LocalDate yesterday = today.minusDays(1);
        return "ma: " + today + ", " + weekday(today)
                + (today.getDayOfWeek() == DayOfWeek.SUNDAY ? " (a hét utolsó napja)" : " (a hét még tart)")
                + "; tegnap: " + yesterday + ", " + weekday(yesterday);
    }

    /** „2026-12-01 (kedd, tegnap)” — the day of a dated row, seen from {@code today}. */
    static String of(LocalDate day, LocalDate today) {
        return day + " (" + weekday(day)
                + (day.equals(today) ? ", ma" : day.equals(today.minusDays(1)) ? ", tegnap" : "") + ")";
    }

    /** A „[kedd, tegnap] 2026-12-01: ” line head; the date stays last so the sensitivity gate still reads the line. */
    static String head(LocalDate day, LocalDate today) {
        return "[" + weekday(day)
                + (day.equals(today) ? ", ma" : day.equals(today.minusDays(1)) ? ", tegnap" : "") + "] " + day + ": ";
    }
}
