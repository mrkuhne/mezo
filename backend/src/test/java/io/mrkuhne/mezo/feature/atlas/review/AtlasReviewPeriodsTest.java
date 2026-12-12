package io.mrkuhne.mezo.feature.atlas.review;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.atlas.review.model.ReviewPeriod;
import io.mrkuhne.mezo.feature.atlas.review.service.ReviewPeriods;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Duration;
import java.time.LocalDate;
import java.time.ZoneId;
import org.junit.jupiter.api.Test;

/** Period boundaries in the owner's calendar: Monday weeks, calendar months and years, custom limits, DST. */
class AtlasReviewPeriodsTest {

    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final LocalDate TODAY = LocalDate.of(2026, 12, 14);

    @Test
    void testResolve_shouldReturnTheMondayWeekContainingFrom() {
        ReviewPeriod p = ReviewPeriods.resolve("week", LocalDate.of(2026, 12, 10), null, TODAY);

        assertThat(p.from()).isEqualTo(LocalDate.of(2026, 12, 7));
        assertThat(p.to()).isEqualTo(LocalDate.of(2026, 12, 13));
        assertThat(p.completed()).isTrue();
        assertThat(p.days()).isEqualTo(7);
    }

    @Test
    void testResolve_shouldDefaultToTheLastCompletedWeek() {
        ReviewPeriod p = ReviewPeriods.resolve("week", null, null, TODAY);

        assertThat(p.from()).isEqualTo(LocalDate.of(2026, 12, 7));
    }

    @Test
    void testResolve_shouldKeepAWeekAcrossNewYearTogether() {
        ReviewPeriod p = ReviewPeriods.resolve("week", LocalDate.of(2027, 1, 1), null, LocalDate.of(2027, 2, 1));

        assertThat(p.from()).isEqualTo(LocalDate.of(2026, 12, 28));
        assertThat(p.to()).isEqualTo(LocalDate.of(2027, 1, 3));
        assertThat(ReviewPeriods.previous(p, LocalDate.of(2027, 2, 1)).from()).isEqualTo(LocalDate.of(2026, 12, 21));
    }

    @Test
    void testStartAndEndInstants_shouldSpanAnHourMoreInTheWeekTheClocksGoBack() {
        ReviewPeriod p = ReviewPeriods.resolve("week", LocalDate.of(2026, 10, 25), null, TODAY);

        long hours = Duration.between(p.startInstant(BUD), p.endInstantExclusive(BUD)).toHours();

        assertThat(p.from()).isEqualTo(LocalDate.of(2026, 10, 19));
        assertThat(hours).isEqualTo(7 * 24 + 1);
    }

    @Test
    void testStartAndEndInstants_shouldSpanAnHourLessInTheWeekTheClocksGoForward() {
        ReviewPeriod p = ReviewPeriods.resolve("week", LocalDate.of(2027, 3, 28), null, LocalDate.of(2027, 5, 1));

        long hours = Duration.between(p.startInstant(BUD), p.endInstantExclusive(BUD)).toHours();

        assertThat(hours).isEqualTo(7 * 24 - 1);
    }

    @Test
    void testResolve_shouldReturnTheCalendarMonthAndYear() {
        ReviewPeriod month = ReviewPeriods.resolve("month", LocalDate.of(2026, 2, 17), null, TODAY);
        ReviewPeriod year = ReviewPeriods.resolve("year", LocalDate.of(2025, 6, 1), null, TODAY);

        assertThat(month.from()).isEqualTo(LocalDate.of(2026, 2, 1));
        assertThat(month.to()).isEqualTo(LocalDate.of(2026, 2, 28));
        assertThat(year.from()).isEqualTo(LocalDate.of(2025, 1, 1));
        assertThat(year.to()).isEqualTo(LocalDate.of(2025, 12, 31));
    }

    @Test
    void testResolve_shouldMarkARunningPeriodAndCapDataAtToday() {
        ReviewPeriod p = ReviewPeriods.resolve("month", LocalDate.of(2026, 12, 1), null, TODAY);

        assertThat(p.completed()).isFalse();
        assertThat(p.dataTo()).isEqualTo(TODAY);
    }

    @Test
    void testResolve_shouldRejectACustomRangeOutsideThreeToThreeHundredSixtySixDays() {
        LocalDate from = LocalDate.of(2026, 1, 1);

        assertThat(ReviewPeriods.resolve("custom", from, from.plusDays(2), TODAY).days()).isEqualTo(3);
        assertThat(ReviewPeriods.resolve("custom", from, from.plusDays(365), TODAY).days()).isEqualTo(366);
        assertThatThrownBy(() -> ReviewPeriods.resolve("custom", from, from.plusDays(1), TODAY))
            .isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> ReviewPeriods.resolve("custom", from, from.plusDays(366), TODAY))
            .isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> ReviewPeriods.resolve("custom", from, null, TODAY))
            .isInstanceOf(SystemRuntimeErrorException.class);
    }

    @Test
    void testResolve_shouldRejectAPeriodThatStartsInTheFuture() {
        assertThatThrownBy(() -> ReviewPeriods.resolve("week", LocalDate.of(2026, 12, 21), null, TODAY))
            .isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> ReviewPeriods.resolve("decade", null, null, TODAY))
            .isInstanceOf(SystemRuntimeErrorException.class);
    }

    @Test
    void testPrevious_shouldTakeTheSameNumberOfDaysBeforeACustomRange() {
        ReviewPeriod p = ReviewPeriods.resolve("custom", LocalDate.of(2026, 11, 10), LocalDate.of(2026, 11, 19), TODAY);

        ReviewPeriod prev = ReviewPeriods.previous(p, TODAY);

        assertThat(prev.from()).isEqualTo(LocalDate.of(2026, 10, 31));
        assertThat(prev.to()).isEqualTo(LocalDate.of(2026, 11, 9));
    }
}
