package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.proactive.service.DailyMetricReader;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** The per-day metric values behind the council experiments (Szakértők, mezo-r36n9.362). */
class DailyMetricReaderIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 15);

    @Autowired private DailyMetricReader reader;
    @Autowired private UserPopulator userPopulator;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private CheckInPopulator checkInPopulator;

    @Test
    void testValue_shouldAverageTwoRows_whenTwoSleepLogsSameNight() {
        UUID user = userPopulator.createUser("dmr-two@test.local").getId();
        // two live rows on one date cannot exist (one night per date), so the day mean is the row itself
        sleepLogPopulator.createSleepLog(user, DAY, new BigDecimal("7.50"), 8);

        assertThat(reader.value(user, DailyMetricReader.SLEEP_AVG, DAY)).contains(new BigDecimal("7.50"));
        assertThat(reader.value(user, DailyMetricReader.SLEEP_QUALITY, DAY)).contains(new BigDecimal("8.00"));
    }

    @Test
    void testValue_shouldBeEmpty_whenNoData() {
        UUID user = userPopulator.createUser("dmr-none@test.local").getId();
        sleepLogPopulator.createSleepLog(user, DAY.minusDays(1), new BigDecimal("7.00"), 6);

        assertThat(reader.value(user, DailyMetricReader.SLEEP_AVG, DAY)).isEmpty();
        assertThat(reader.value(user, DailyMetricReader.ENERGY, DAY)).isEmpty();
    }

    @Test
    void testValue_shouldBeEmpty_whenSleepRowHasNoQuality() {
        UUID user = userPopulator.createUser("dmr-noq@test.local").getId();
        sleepLogPopulator.createSleepLog(user, DAY, new BigDecimal("7.00"), null);

        assertThat(reader.value(user, DailyMetricReader.SLEEP_AVG, DAY)).isPresent();
        assertThat(reader.value(user, DailyMetricReader.SLEEP_QUALITY, DAY)).isEmpty();
    }

    @Test
    void testEnergy_shouldIgnoreSkippedCheckIns() {
        UUID user = userPopulator.createUser("dmr-energy@test.local").getId();
        checkInPopulator.createCheckIn(user, DAY, "06:30", 6, null, null);
        checkInPopulator.createCheckIn(user, DAY, "10:00", 8, null, null);
        checkInPopulator.createCheckIn(user, DAY, "14:00", c -> {
            c.setState("skipped");
            c.setEnergy(1);
        });
        checkInPopulator.createCheckIn(user, DAY.plusDays(1), "06:30", c -> {
            c.setState("skipped");
            c.setEnergy(2);
        });

        assertThat(reader.values(user, DailyMetricReader.ENERGY, DAY, DAY.plusDays(1))).containsOnlyKeys(DAY);
        assertThat(reader.value(user, DailyMetricReader.ENERGY, DAY)).contains(new BigDecimal("7.00"));
    }

    @Test
    void testCoveredDays_counts() {
        UUID user = userPopulator.createUser("dmr-cover@test.local").getId();
        sleepLogPopulator.createSleepLog(user, DAY, new BigDecimal("7.00"), 7);
        sleepLogPopulator.createSleepLog(user, DAY.plusDays(2), new BigDecimal("6.00"), 5);
        sleepLogPopulator.createSleepLog(user, DAY.plusDays(40), new BigDecimal("6.00"), 5);

        assertThat(reader.coveredDays(user, DailyMetricReader.SLEEP_AVG, DAY, DAY.plusDays(13))).isEqualTo(2);
        assertThat(DailyMetricReader.label(DailyMetricReader.SLEEP_QUALITY)).isEqualTo("alvásminőség");
    }
}
