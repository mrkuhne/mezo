package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.feature.credit.entity.Period;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;

/** mezo-r36n9.458 spec §4.6: where an allowance period starts and when it resets. Pure. */
public final class CreditPeriods {

    private CreditPeriods() {
    }

    /** The first day of the period that contains {@code today}; {@code anchor} carries the cycle's day of month. */
    public static LocalDate start(Period period, LocalDate anchor, LocalDate today) {
        return switch (period) {
            case DAY -> today;
            case WEEK -> today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
            case MONTH -> {
                LocalDate thisMonth = cycleDayIn(anchor, today.withDayOfMonth(1));
                yield !today.isBefore(thisMonth) ? thisMonth : cycleDayIn(anchor, today.withDayOfMonth(1).minusMonths(1));
            }
        };
    }

    /** The first day of the next period (the reset day the app shows). */
    public static LocalDate next(Period period, LocalDate anchor, LocalDate today) {
        return switch (period) {
            case DAY -> today.plusDays(1);
            case WEEK -> start(period, anchor, today).plusWeeks(1);
            case MONTH -> cycleDayIn(anchor, start(period, anchor, today).withDayOfMonth(1).plusMonths(1));
        };
    }

    private static LocalDate cycleDayIn(LocalDate anchor, LocalDate firstOfMonth) {
        return firstOfMonth.withDayOfMonth(Math.min(anchor.getDayOfMonth(), firstOfMonth.lengthOfMonth()));
    }
}
