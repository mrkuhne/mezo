package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class WeeklyPredictionGuardTest {

    private static boolean ok(String metric, String op, String value, String baseline) {
        return WeeklyPredictionGuard.accept(metric, op, value == null ? null : new BigDecimal(value),
                baseline == null ? null : new BigDecimal(baseline));
    }

    @Test
    void testAccept_nearThreshold() {
        assertThat(ok("sleep_avg", "gt", "7.0", "6.9")).isTrue();
        assertThat(ok("training_volume", "gt", "4", "4")).isTrue();
        assertThat(ok("weight_trend", "lt", "82.0", "82.4")).isTrue();
    }

    @Test
    void testReject_tooFarFromLastWeek() {
        assertThat(ok("sleep_avg", "gt", "9.0", "6.9")).isFalse();
        assertThat(ok("training_volume", "gt", "8", "4")).isFalse();
        assertThat(ok("weight_trend", "lt", "80.0", "82.4")).isFalse();
    }

    @Test
    void testReject_outsidePlausibleBand() {
        assertThat(ok("sleep_avg", "gt", "12", "11.5")).isFalse();
        assertThat(ok("sleep_avg", "lt", "2.5", "3.5")).isFalse();
        assertThat(ok("training_volume", "gt", "15", "13")).isFalse();
    }

    /** Review finding: workouts count distinct days (max 7), and a threshold at the band's edge can never come true. */
    @Test
    void testReject_unreachableThreshold() {
        assertThat(ok("training_volume", "gt", "7", "6")).isFalse();
        assertThat(ok("training_volume", "gt", "8", "6")).isFalse();
        assertThat(ok("training_volume", "lt", "0", "1")).isFalse();
        assertThat(ok("training_volume", "gt", "6", "6")).isTrue();
        assertThat(ok("training_volume", "lt", "1", "1")).isTrue();
    }

    @Test
    void testReject_missingOrUnknown() {
        assertThat(ok("sleep_avg", null, "7", "6.9")).isFalse();
        assertThat(ok("sleep_avg", "gt", null, "6.9")).isFalse();
        assertThat(ok("sleep_avg", "gt", "7", null)).isFalse();
        assertThat(ok("sleep_avg", "eq", "7", "6.9")).isFalse();
        assertThat(ok("steps", "gt", "7", "6.9")).isFalse();
    }
}
