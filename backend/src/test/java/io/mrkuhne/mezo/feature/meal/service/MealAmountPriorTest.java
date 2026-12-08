package io.mrkuhne.mezo.feature.meal.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.meal.service.MealAmountPrior.AmountBasis;
import io.mrkuhne.mezo.feature.meal.service.MealAmountPrior.ResolvedAmount;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.AmountSource;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.RecognizedItem;
import java.math.BigDecimal;
import java.util.List;
import org.junit.jupiter.api.Test;

class MealAmountPriorTest {

    private static RecognizedItem item(String amount, String unit, AmountSource source) {
        return new RecognizedItem("tojás", List.of(), new BigDecimal(amount), unit, source,
            null, null, null, null, null, null, null, null);
    }

    private static List<BigDecimal> past(String... amounts) {
        return java.util.Arrays.stream(amounts).map(BigDecimal::new).toList();
    }

    @Test
    void stated_wins_over_usual() {
        ResolvedAmount r = MealAmountPrior.resolve(item("2", "db", AmountSource.STATED), past("3", "3", "3", "4"));

        assertThat(r.basis()).isEqualTo(AmountBasis.STATED);
        assertThat(r.amount()).isEqualByComparingTo("2");
        assertThat(r.unit()).isEqualTo("db");
    }

    @Test
    void three_logs_gives_median() {
        ResolvedAmount r = MealAmountPrior.resolve(item("100", "g", AmountSource.ESTIMATED), past("60", "90", "50"));

        assertThat(r.basis()).isEqualTo(AmountBasis.USUAL);
        assertThat(r.amount()).isEqualByComparingTo("60");
        assertThat(r.unit()).isEqualTo("g");
    }

    @Test
    void two_logs_falls_back_to_estimate() {
        ResolvedAmount r = MealAmountPrior.resolve(item("100", "g", AmountSource.ESTIMATED), past("60", "90"));

        assertThat(r.basis()).isEqualTo(AmountBasis.ESTIMATED);
        assertThat(r.amount()).isEqualByComparingTo("100");
    }

    @Test
    void textOnlyCapture_statedCountWins() {
        ResolvedAmount r = MealAmountPrior.resolve(item("1", "szelet", AmountSource.STATED), List.of());

        assertThat(r.basis()).isEqualTo(AmountBasis.STATED);
    }
}
