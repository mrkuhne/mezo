package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.boop.service.NightFacts.Night;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.618: which day a bedtime belongs to. */
class NightEveningReaderTest {

    private static final LocalDate DAY = LocalDate.of(2026, 11, 10);

    @Test
    void testBed_shouldBeTheEveningBefore_orTheSameDayWhenTheClockAllowsIt() {
        assertThat(bed("23:10", "06:50")).isEqualTo(DAY.minusDays(1).atTime(23, 10));
        assertThat(bed("00:35", "06:50")).isEqualTo(DAY.atTime(0, 35));
        assertThat(bed("09:30", "16:10")).isEqualTo(DAY.atTime(9, 30)); // after a night out
        assertThat(bed("15:20", "20:45")).isEqualTo(DAY.atTime(15, 20)); // typed in by hand; it was read as the day before
        assertThat(bed("20:00", "20:00")).isEqualTo(DAY.minusDays(1).atTime(20, 0));
    }

    @Test
    void testBed_shouldGoByTheHour_whenTheWakeTimeIsUnknown() {
        assertThat(bed("23:10", null)).isEqualTo(DAY.minusDays(1).atTime(23, 10));
        assertThat(bed("00:35", "24:00")).isEqualTo(DAY.atTime(0, 35));
        assertThat(bed(null, "06:50")).isNull();
        assertThat(bed("24:00", "06:50")).isNull();
    }

    private static LocalDateTime bed(String bedtime, String wakeup) {
        return NightEveningReader.bed(new Night(DAY, bedtime, wakeup, 400, null, null, null, null, null, null, "Oura", List.of()));
    }
}
