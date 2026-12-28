package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import org.junit.jupiter.api.Test;

class FeedDaysTest {

    private static final LocalDate WEDNESDAY = LocalDate.of(2026, 12, 2);

    @Test
    void testHeader_shouldNameTodayAndYesterday_whenTheWeekStillRuns() {
        assertThat(FeedDays.header(WEDNESDAY))
                .isEqualTo("ma: 2026-12-02, szerda (a hét még tart); tegnap: 2026-12-01, kedd");
        assertThat(FeedDays.header(LocalDate.of(2026, 12, 6))).contains("vasárnap (a hét utolsó napja)");
    }

    @Test
    void testHead_shouldLabelTheDay_whenSeenFromToday() {
        assertThat(FeedDays.head(WEDNESDAY.minusDays(1), WEDNESDAY)).isEqualTo("[kedd, tegnap] 2026-12-01: ");
        assertThat(FeedDays.head(WEDNESDAY.minusDays(2), WEDNESDAY)).isEqualTo("[hétfő] 2026-11-30: ");
        assertThat(FeedDays.of(WEDNESDAY, WEDNESDAY)).isEqualTo("2026-12-02 (szerda, ma)");
    }
}
