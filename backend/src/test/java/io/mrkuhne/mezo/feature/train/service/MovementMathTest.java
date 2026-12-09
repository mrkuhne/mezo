package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.api.Test;

class MovementMathTest {

    @Test
    void testZone_shouldBeFive_whenAtNinetyPercent() {
        assertThat(MovementMath.maxHr(24)).isEqualTo(196);
        assertThat(MovementMath.zone(176, 196)).isEqualTo(5);
        assertThat(MovementMath.zone(97, 196)).isZero();
    }

    @Test
    void testEffort_shouldBeEight_whenMeanRirTwo() {
        MovementMath.Effort e = MovementMath.effort(List.of(2, 2, 2), List.of()).orElseThrow();
        assertThat(e.score()).isEqualTo(8);
        assertThat(e.nudge()).isZero();
    }

    @Test
    void testEffort_shouldClampAtFive_whenMeanRirSix() {
        assertThat(MovementMath.effort(List.of(6, 6), List.of()).orElseThrow().score()).isEqualTo(5);
    }

    @Test
    void testEffort_shouldAddOne_whenMajorityTooMuch() {
        MovementMath.Effort e = MovementMath.effort(List.of(2, 2), List.of(3, 3, 1)).orElseThrow();
        assertThat(e.score()).isEqualTo(9);
        assertThat(e.nudge()).isEqualTo(1);
    }

    @Test
    void testEffort_shouldBeEmpty_whenNoRir() {
        assertThat(MovementMath.effort(List.of(), List.of(3))).isEmpty();
    }

    @Test
    void testLoadRatio_shouldBeEmpty_whenThreeDays() {
        assertThat(MovementMath.loadRatio(7200, List.of(4000L, 6000L, 8000L))).isEmpty();
    }

    @Test
    void testLoadRatio_shouldDivideByMedian() {
        assertThat(MovementMath.loadRatio(7200, List.of(4000L, 6000L, 8400L, 9000L))).hasValue(1.0);
        assertThat(MovementMath.loadLevel(1.0)).isEqualTo(0.5);
    }

    @Test
    void testBodyweightShare_shouldBeOne_forHuzodzkodas() {
        assertThat(MovementMath.bodyweightShare("Húzódzkodás")).isEqualTo(1.0);
        assertThat(MovementMath.bodyweightShare("Fekvőtámasz")).isEqualTo(0.65);
        assertThat(MovementMath.bodyweightShare("Hasprés")).isEqualTo(0.5);
    }

    @Test
    void testTrimp_shouldMultiplyMinutesByZone() {
        assertThat(MovementMath.trimpFromAverage(150, 50, 196)).isEqualTo(150); // 150/196 = 76 % → zone 3
        assertThat(MovementMath.cardioLevel(500)).isEqualTo(1.0);
    }
}
