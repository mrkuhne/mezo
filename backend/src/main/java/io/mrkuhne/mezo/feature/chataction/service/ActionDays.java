package io.mrkuhne.mezo.feature.chataction.service;

import java.time.LocalDate;

/** Which days a card may write to. */
public final class ActionDays {

    /** The logs' own capture window. */
    static final int BACK_DAYS = 7;

    private ActionDays() {
    }

    /** A log's day: today or at most a week back. */
    public static LocalDate recent(LocalDate date, LocalDate today) {
        if (date.isAfter(today) || date.isBefore(today.minusDays(BACK_DAYS))) {
            throw ChatActionErrors.field("date");
        }
        return date;
    }
}
