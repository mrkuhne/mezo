package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class WeekOutcomeTextTest {

    @Test
    void testOf_perMetric() {
        assertThat(WeekOutcomeText.of("sleep_avg", new BigDecimal("7.05"))).isEqualTo("7,1 óra lett");
        assertThat(WeekOutcomeText.of("training_volume", new BigDecimal("5"))).isEqualTo("5 edzés lett");
        assertThat(WeekOutcomeText.of("weight_trend", new BigDecimal("82.14"))).isEqualTo("82,1 kg lett");
    }
}
