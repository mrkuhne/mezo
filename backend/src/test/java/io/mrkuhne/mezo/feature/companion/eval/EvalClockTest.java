package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZonedDateTime;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/** The pinned day of the full measurement (mezo-r36n9.534): the JVM's clock moves, the machine's does not. */
class EvalClockTest {

    private static final LocalDate DAY = LocalDate.of(2026, 3, 11);
    private static final Instant TEN_IN_BUDAPEST = DAY.atTime(10, 0).atZone(ModelComparePersonas.BUDAPEST).toInstant();

    @BeforeAll
    static void installTwice() {
        EvalClock.install();
        EvalClock.install();
    }

    @AfterEach
    void backToRealTime() {
        EvalClock.reset();
    }

    @Test
    void at_shouldShiftLocalDateAndInstant() {
        EvalClock.at(DAY);

        assertThat(Instant.now()).isBetween(TEN_IN_BUDAPEST.minusSeconds(2), TEN_IN_BUDAPEST.plusSeconds(60));
        assertThat(LocalDate.now()).isEqualTo(DAY);
        assertThat(LocalDate.now(ModelComparePersonas.BUDAPEST)).isEqualTo(DAY);
        assertThat(LocalDateTime.now(ModelComparePersonas.BUDAPEST).toLocalTime())
            .isBetween(LocalTime.of(9, 59, 58), LocalTime.of(10, 1));
        assertThat(ZonedDateTime.now(ModelComparePersonas.BUDAPEST).toLocalDate()).isEqualTo(DAY);
    }

    @Test
    void at_shouldLeaveSystemTimeMillisAlone() {
        long before = System.currentTimeMillis();

        EvalClock.at(DAY);

        assertThat(System.currentTimeMillis() - before).isBetween(0L, 60_000L);
        assertThat(Duration.between(Instant.ofEpochMilli(before), Instant.now()).abs()).isGreaterThan(Duration.ofDays(1));
    }

    @Test
    void at_shouldMoveAgain_whenCalledTwice() {
        EvalClock.at(DAY);
        EvalClock.at(DAY.plusDays(40));

        assertThat(LocalDate.now(ModelComparePersonas.BUDAPEST)).isEqualTo(DAY.plusDays(40));
    }

    @Test
    void reset_shouldReturnToRealTime() {
        EvalClock.at(DAY);

        EvalClock.reset();

        assertThat(Duration.between(Instant.ofEpochMilli(System.currentTimeMillis()), Instant.now()).abs())
            .isLessThan(Duration.ofSeconds(5));
    }

    @Test
    void pinnedDay_shouldDefaultToTheAgreedDayAndFollowTheProperty() {
        String previous = System.getProperty("mezo.eval.day");
        try {
            System.clearProperty("mezo.eval.day");
            assertThat(EvalClock.pinnedDay()).isEqualTo(LocalDate.of(2026, 12, 2));
            System.setProperty("mezo.eval.day", "2027-01-06");
            assertThat(EvalClock.pinnedDay()).isEqualTo(LocalDate.of(2027, 1, 6));
        } finally {
            if (previous == null) {
                System.clearProperty("mezo.eval.day");
            } else {
                System.setProperty("mezo.eval.day", previous);
            }
        }
    }
}
