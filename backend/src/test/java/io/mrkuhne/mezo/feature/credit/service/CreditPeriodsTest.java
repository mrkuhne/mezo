package io.mrkuhne.mezo.feature.credit.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.credit.entity.Period;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.458 spec §4.6: monthly allowances follow the subscription cycle, weekly ones the ISO week. */
class CreditPeriodsTest {

    @Test
    void monthStartsOnTheCycleDay() {
        LocalDate anchor = LocalDate.of(2026, 11, 20);
        assertThat(CreditPeriods.start(Period.MONTH, anchor, LocalDate.of(2026, 12, 19))).isEqualTo(LocalDate.of(2026, 11, 20));
        assertThat(CreditPeriods.start(Period.MONTH, anchor, LocalDate.of(2026, 12, 20))).isEqualTo(LocalDate.of(2026, 12, 20));
        assertThat(CreditPeriods.next(Period.MONTH, anchor, LocalDate.of(2026, 12, 19))).isEqualTo(LocalDate.of(2026, 12, 20));
    }

    @Test
    void cycleDay31ClampsToShortMonths() {
        LocalDate anchor = LocalDate.of(2026, 1, 31);
        assertThat(CreditPeriods.start(Period.MONTH, anchor, LocalDate.of(2026, 2, 28))).isEqualTo(LocalDate.of(2026, 2, 28));
        assertThat(CreditPeriods.start(Period.MONTH, anchor, LocalDate.of(2026, 2, 27))).isEqualTo(LocalDate.of(2026, 1, 31));
        assertThat(CreditPeriods.start(Period.MONTH, anchor, LocalDate.of(2026, 3, 30))).isEqualTo(LocalDate.of(2026, 2, 28));
        assertThat(CreditPeriods.start(Period.MONTH, anchor, LocalDate.of(2026, 3, 31))).isEqualTo(LocalDate.of(2026, 3, 31));
    }

    @Test
    void weekStartsMondayAndDayIsToday() {
        LocalDate sunday = LocalDate.of(2026, 12, 13);
        assertThat(CreditPeriods.start(Period.WEEK, sunday, sunday)).isEqualTo(LocalDate.of(2026, 12, 7));
        assertThat(CreditPeriods.next(Period.WEEK, sunday, sunday)).isEqualTo(LocalDate.of(2026, 12, 14));
        assertThat(CreditPeriods.start(Period.DAY, sunday, sunday)).isEqualTo(sunday);
        assertThat(CreditPeriods.next(Period.DAY, sunday, sunday)).isEqualTo(LocalDate.of(2026, 12, 14));
    }
}
