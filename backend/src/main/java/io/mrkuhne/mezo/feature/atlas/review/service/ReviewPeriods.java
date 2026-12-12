package io.mrkuhne.mezo.feature.atlas.review.service;

import io.mrkuhne.mezo.feature.atlas.review.model.ReviewPeriod;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import org.springframework.http.HttpStatus;

/**
 * Period arithmetic of the review, in the owner's calendar: the week is Monday to Sunday, the month and the year are
 * the calendar ones. Pure: "today" is passed in (the owner's today, never the server's), so the cut is always at the
 * owner's midnight and not at UTC midnight like the old weekly review window.
 */
public final class ReviewPeriods {

    public static final int CUSTOM_MIN_DAYS = 3;
    public static final int CUSTOM_MAX_DAYS = 366;

    private ReviewPeriods() {
    }

    /**
     * The period asked for. For week / month / year it is the calendar one containing {@code from}; without
     * {@code from} the last completed one. A custom range needs both ends, 3 to 366 days. A period that starts after
     * today is a 400.
     */
    public static ReviewPeriod resolve(String kind, LocalDate from, LocalDate to, LocalDate today) {
        if (kind == null) {
            throw invalid("kind");
        }
        ReviewPeriod period = switch (kind) {
            case ReviewPeriod.WEEK -> {
                LocalDate anchor = from != null ? from : today.minusWeeks(1);
                LocalDate start = anchor.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
                yield make(kind, start, start.plusDays(6), today);
            }
            case ReviewPeriod.MONTH -> {
                LocalDate anchor = from != null ? from : today.minusMonths(1);
                LocalDate start = anchor.withDayOfMonth(1);
                yield make(kind, start, start.with(TemporalAdjusters.lastDayOfMonth()), today);
            }
            case ReviewPeriod.YEAR -> {
                LocalDate anchor = from != null ? from : today.minusYears(1);
                LocalDate start = anchor.withDayOfYear(1);
                yield make(kind, start, start.with(TemporalAdjusters.lastDayOfYear()), today);
            }
            case ReviewPeriod.CUSTOM -> {
                if (from == null) {
                    throw invalid("from");
                }
                if (to == null) {
                    throw invalid("to");
                }
                long days = ChronoUnit.DAYS.between(from, to) + 1;
                if (days < CUSTOM_MIN_DAYS || days > CUSTOM_MAX_DAYS) {
                    throw invalid("to");
                }
                yield make(kind, from, to, today);
            }
            default -> throw invalid("kind");
        };
        if (period.from().isAfter(today)) {
            throw invalid("from");
        }
        return period;
    }

    /** The previous equal period: the previous week / month / year, or for a custom range the same number of days right before it. */
    public static ReviewPeriod previous(ReviewPeriod period, LocalDate today) {
        return switch (period.kind()) {
            case ReviewPeriod.WEEK -> make(period.kind(), period.from().minusWeeks(1), period.to().minusWeeks(1), today);
            case ReviewPeriod.MONTH -> {
                LocalDate start = period.from().minusMonths(1);
                yield make(period.kind(), start, start.with(TemporalAdjusters.lastDayOfMonth()), today);
            }
            case ReviewPeriod.YEAR -> make(period.kind(), period.from().minusYears(1), period.to().minusYears(1), today);
            default -> {
                int days = period.days();
                yield make(period.kind(), period.from().minusDays(days), period.from().minusDays(1), today);
            }
        };
    }

    /** The calendar period of the same kind that contains the day after the period ends. */
    public static ReviewPeriod next(ReviewPeriod period, LocalDate today) {
        return switch (period.kind()) {
            case ReviewPeriod.WEEK -> make(period.kind(), period.from().plusWeeks(1), period.to().plusWeeks(1), today);
            case ReviewPeriod.MONTH -> {
                LocalDate start = period.from().plusMonths(1);
                yield make(period.kind(), start, start.with(TemporalAdjusters.lastDayOfMonth()), today);
            }
            case ReviewPeriod.YEAR -> make(period.kind(), period.from().plusYears(1), period.to().plusYears(1), today);
            default -> {
                int days = period.days();
                yield make(period.kind(), period.to().plusDays(1), period.to().plusDays(days), today);
            }
        };
    }

    public static ReviewPeriod make(String kind, LocalDate from, LocalDate to, LocalDate today) {
        boolean completed = to.isBefore(today);
        return new ReviewPeriod(kind, from, to, completed ? to : (today.isBefore(from) ? from.minusDays(1) : today), completed);
    }

    private static SystemRuntimeErrorException invalid(String field) {
        return new SystemRuntimeErrorException(
            SystemMessage.field("VALIDATION_INVALID_VALUE", field).build(), HttpStatus.BAD_REQUEST);
    }
}
