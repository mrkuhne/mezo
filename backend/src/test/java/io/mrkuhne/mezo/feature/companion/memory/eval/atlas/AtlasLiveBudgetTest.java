package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class AtlasLiveBudgetTest {

    @Test
    void testExhausted_shouldStopAtTheCap() {
        assertThat(AtlasLiveBudget.exhausted(new BigDecimal("2.99"), new BigDecimal("3.00"))).isFalse();
        assertThat(AtlasLiveBudget.exhausted(new BigDecimal("3.00"), new BigDecimal("3.00"))).isTrue();
    }

    @Test
    void testCap_shouldNeverExceedThreeDollars() {
        System.setProperty("atlas.eval.budget-usd", "50");
        try {
            assertThat(AtlasLiveBudget.cap()).isEqualByComparingTo("3.00");
        } finally {
            System.clearProperty("atlas.eval.budget-usd");
        }
    }
}
