package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Instant;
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

    private static final Instant T0 = Instant.parse("2026-06-01T07:00:00Z");

    private static DayMovementHealthPort.HeartPoint bucket(int minuteOffset, int bpm) {
        Instant at = T0.plusSeconds(minuteOffset * 60L);
        return new DayMovementHealthPort.HeartPoint(at, at.plusSeconds(300), bpm);
    }

    @Test
    void testZoneSeconds_shouldSplitBucketsByZone() {
        List<DayMovementHealthPort.HeartPoint> points = List.of(bucket(0, 140), bucket(5, 160), bucket(10, 180));
        int[] zones = MovementMath.zoneSeconds(points, T0, T0.plusSeconds(900), 196);
        assertThat(zones).containsExactly(0, 0, 300, 300, 300);
        // 5 min × zone 3 + 5 × 4 + 5 × 5
        assertThat(MovementMath.trimpFromSamples(points, T0, T0.plusSeconds(900), 196)).isEqualTo(60);
    }

    @Test
    void testZoneSeconds_shouldClipToWindow() {
        // The window ends two minutes into the second bucket; a bucket starting before the window is not counted,
        // nor is one below zone 1.
        List<DayMovementHealthPort.HeartPoint> points =
            List.of(bucket(-5, 180), bucket(0, 160), bucket(5, 160), bucket(10, 90));
        int[] zones = MovementMath.zoneSeconds(points, T0, T0.plusSeconds(420), 196);
        assertThat(zones).containsExactly(0, 0, 0, 420, 0);
    }

    @Test
    void testZoneSeconds_shouldCountTheBucketStraddlingTheStart() {
        // A bucket from three minutes before the start counts its two minutes inside the window.
        List<DayMovementHealthPort.HeartPoint> points = List.of(bucket(-3, 180), bucket(2, 160));
        int[] zones = MovementMath.zoneSeconds(points, T0, T0.plusSeconds(240), 196);
        assertThat(zones).containsExactly(0, 0, 0, 120, 120);
    }
}
