package io.mrkuhne.mezo.feature.character.service.szakertok;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;

class WeeklyPredictionViewTest {

    /** Review finding: a week that ended with too little data waits for a week, it does not „turn out tomorrow”. */
    @Test
    void testPendingNote_afterTheWeek() {
        LocalDate sunday = LocalDate.of(2026, 12, 13);
        assertThat(WeeklyPredictionView.pendingNote(sunday, sunday)).isEqualTo("hétfő reggel kiderül");
        assertThat(WeeklyPredictionView.pendingNote(sunday, sunday.plusDays(2)))
                .isEqualTo("kevés volt az adat, jövő hétfőn újra megnézem");
    }

    @Test
    void testMetricLabel_perMetric() {
        assertThat(WeeklyPredictionView.metricLabel("sleep_avg")).isEqualTo("óra alvás · heti átlag");
        assertThat(WeeklyPredictionView.metricLabel("training_volume")).isEqualTo("edzés a héten");
        assertThat(WeeklyPredictionView.metricLabel("weight_trend")).isEqualTo("kg · heti átlag");
    }

    @Test
    void testValue_thresholdWithoutTrailingZeros() {
        assertThat(WeeklyPredictionView.value("gt", new BigDecimal("7.00"))).isEqualTo("> 7");
        assertThat(WeeklyPredictionView.value("lt", new BigDecimal("6.50"))).isEqualTo("< 6,5");
    }

    @Test
    void testBaseline_lastWeek() {
        assertThat(WeeklyPredictionView.baseline("sleep_avg", new BigDecimal("6.90"))).isEqualTo("múlt héten 6,9");
        assertThat(WeeklyPredictionView.baseline("training_volume", new BigDecimal("4.00"))).isEqualTo("múlt héten 4");
        assertThat(WeeklyPredictionView.baseline("weight_trend", new BigDecimal("82.40"))).isEqualTo("múlt héten 82,4");
        assertThat(WeeklyPredictionView.baseline("sleep_avg", null)).isNull();
    }
}
