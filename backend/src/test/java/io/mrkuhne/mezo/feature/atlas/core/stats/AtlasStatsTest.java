package io.mrkuhne.mezo.feature.atlas.core.stats;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import org.junit.jupiter.api.Test;

class AtlasStatsTest {

    private static final LocalDate D = LocalDate.of(2026, 12, 1);

    private static Map<LocalDate, Double> series(double... values) {
        Map<LocalDate, Double> m = new TreeMap<>();
        for (int i = 0; i < values.length; i++) {
            m.put(D.plusDays(i), values[i]);
        }
        return m;
    }

    @Test
    void testMean_shouldIgnoreNonFiniteValues_whenInputHasNaNAndNulls() {
        assertThat(AtlasStats.mean(Arrays.asList(1.0, 2.0, 3.0, Double.NaN, null, Double.POSITIVE_INFINITY)).getAsDouble())
            .isEqualTo(2.0);
    }

    @Test
    void testMean_shouldBeEmpty_whenNoValues() {
        assertThat(AtlasStats.mean(List.of())).isEmpty();
        assertThat(AtlasStats.mean(null)).isEmpty();
        assertThat(AtlasStats.mean(List.of(Double.NaN))).isEmpty();
    }

    @Test
    void testMedian_shouldAverageTheMiddlePair_whenCountIsEven() {
        assertThat(AtlasStats.median(List.of(4.0, 1.0, 3.0, 2.0)).getAsDouble()).isEqualTo(2.5);
        assertThat(AtlasStats.median(List.of(5.0, 1.0, 3.0)).getAsDouble()).isEqualTo(3.0);
        assertThat(AtlasStats.median(List.of(7.0)).getAsDouble()).isEqualTo(7.0);
        assertThat(AtlasStats.median(List.of())).isEmpty();
    }

    @Test
    void testMedian_shouldHandleTies() {
        assertThat(AtlasStats.median(List.of(2.0, 2.0, 2.0, 9.0)).getAsDouble()).isEqualTo(2.0);
    }

    @Test
    void testSampleSd_shouldUseNMinusOne_andBeEmptyBelowTwoValues() {
        assertThat(AtlasStats.sampleSd(List.of(2.0, 4.0, 4.0, 4.0, 5.0, 5.0, 7.0, 9.0)).getAsDouble())
            .isCloseTo(2.13809, within(1e-4));
        assertThat(AtlasStats.sampleSd(List.of(3.0))).isEmpty();
        assertThat(AtlasStats.sampleSd(List.of(3.0, Double.NaN))).isEmpty();
        assertThat(AtlasStats.sampleSd(List.of(3.0, 3.0)).getAsDouble()).isZero();
    }

    @Test
    void testZScore_shouldBeEmpty_whenSdIsZeroOrNotFinite() {
        assertThat(AtlasStats.zScore(12, 10, 2).getAsDouble()).isEqualTo(1.0);
        assertThat(AtlasStats.zScore(12, 10, 0)).isEmpty();
        assertThat(AtlasStats.zScore(12, 10, Double.NaN)).isEmpty();
        assertThat(AtlasStats.zScore(Double.NaN, 10, 2)).isEmpty();
        assertThat(AtlasStats.zScore(12, 10, -1)).isEmpty();
    }

    @Test
    void testPercentile_shouldInterpolateLinearly() {
        List<Double> v = List.of(10.0, 20.0, 30.0, 40.0);
        assertThat(AtlasStats.percentile(v, 0.0).getAsDouble()).isEqualTo(10.0);
        assertThat(AtlasStats.percentile(v, 1.0).getAsDouble()).isEqualTo(40.0);
        assertThat(AtlasStats.percentile(v, 0.5).getAsDouble()).isEqualTo(25.0);
        assertThat(AtlasStats.percentile(v, 0.25).getAsDouble()).isEqualTo(17.5);
        assertThat(AtlasStats.percentile(List.of(5.0), 0.9).getAsDouble()).isEqualTo(5.0);
    }

    @Test
    void testPercentile_shouldBeEmpty_whenPOutOfRangeOrNoValues() {
        assertThat(AtlasStats.percentile(List.of(1.0, 2.0), 1.1)).isEmpty();
        assertThat(AtlasStats.percentile(List.of(1.0, 2.0), -0.1)).isEmpty();
        assertThat(AtlasStats.percentile(List.of(1.0, 2.0), Double.NaN)).isEmpty();
        assertThat(AtlasStats.percentile(List.of(), 0.5)).isEmpty();
    }

    @Test
    void testCoverage_shouldCountDaysWithAFiniteValue() {
        Map<LocalDate, Double> s = series(1, Double.NaN, 3);
        assertThat(AtlasStats.coverage(s, D, D.plusDays(3))).isEqualTo(0.5);
        assertThat(AtlasStats.coverage(s, D.plusDays(5), D.plusDays(6))).isZero();
        assertThat(AtlasStats.coverage(s, D.plusDays(3), D)).isZero();
    }

    @Test
    void testBaseline_shouldCoverTheWindowBeforeAsOfAndExcludeAsOf() {
        Map<LocalDate, Double> s = series(10, 12, 14, 16, 100);
        Baseline b = AtlasStats.baseline(s, D.plusDays(4), 4);
        assertThat(b.from()).isEqualTo(D);
        assertThat(b.to()).isEqualTo(D.plusDays(3));
        assertThat(b.n()).isEqualTo(4);
        assertThat(b.mean().getAsDouble()).isEqualTo(13.0);
        assertThat(b.coverage()).isEqualTo(1.0);
    }

    @Test
    void testBaseline_shouldBeEmptyWithZeroCoverage_whenNothingInTheWindow() {
        Baseline b = AtlasStats.baseline(series(1, 2), D.plusDays(20), 7);
        assertThat(b.n()).isZero();
        assertThat(b.mean()).isEmpty();
        assertThat(b.sd()).isEmpty();
        assertThat(b.coverage()).isZero();
        assertThat(AtlasStats.baseline(series(1, 2), D.plusDays(20), 0).n()).isZero();
    }

    @Test
    void testSlopePerDay_shouldFitALine_andRespectGaps() {
        assertThat(AtlasStats.slopePerDay(series(1, 3, 5, 7)).getAsDouble()).isCloseTo(2.0, within(1e-9));
        Map<LocalDate, Double> gap = new TreeMap<>();
        gap.put(D, 0.0);
        gap.put(D.plusDays(2), 4.0);
        gap.put(D.plusDays(4), 8.0);
        assertThat(AtlasStats.slopePerDay(gap).getAsDouble()).isCloseTo(2.0, within(1e-9));
        assertThat(AtlasStats.slopePerDay(series(5, 5, 5)).getAsDouble()).isZero();
    }

    @Test
    void testSlopePerDay_shouldBeEmpty_whenBelowThreePoints() {
        assertThat(AtlasStats.slopePerDay(series(1, 2))).isEmpty();
        assertThat(AtlasStats.slopePerDay(series(1, Double.NaN, 3))).isEmpty();
        assertThat(AtlasStats.slopePerDay(Map.of())).isEmpty();
    }

    @Test
    void testOutliers_shouldUseTukeyFences_andKeepOrder() {
        List<Double> v = new ArrayList<>(List.of(10.0, 11.0, 12.0, 11.0, 10.0, 50.0, 12.0, -30.0));
        assertThat(AtlasStats.outliers(v)).containsExactly(50.0, -30.0);
    }

    @Test
    void testOutliers_shouldBeEmpty_whenBelowFiveValuesOrNoneOutside() {
        assertThat(AtlasStats.outliers(List.of(1.0, 2.0, 3.0, 100.0))).isEmpty();
        assertThat(AtlasStats.outliers(List.of(1.0, 2.0, 3.0, 4.0, 5.0))).isEmpty();
        assertThat(AtlasStats.outliers(List.of(5.0, 5.0, 5.0, 5.0, 5.0))).isEmpty();
    }

    @Test
    void testPartialCorrelation_shouldRemoveTheThirdVariable() {
        // x and y correlate only through z: rxy = rxz * ryz, so the partial correlation is 0
        assertThat(AtlasStats.partialCorrelation(0.36, 0.6, 0.6).getAsDouble()).isCloseTo(0.0, within(1e-9));
        assertThat(AtlasStats.partialCorrelation(0.5, 0.3, 0.2).getAsDouble()).isCloseTo(0.4707, within(1e-3));
    }

    @Test
    void testPartialCorrelation_shouldBeEmpty_whenUndefined() {
        assertThat(AtlasStats.partialCorrelation(0.5, 1.0, 0.2)).isEmpty();
        assertThat(AtlasStats.partialCorrelation(1.5, 0.1, 0.2)).isEmpty();
        assertThat(AtlasStats.partialCorrelation(Double.NaN, 0.1, 0.2)).isEmpty();
    }

    @Test
    void testCorrelationInterval_shouldMatchFishersZ() {
        double[] ci = AtlasStats.correlationInterval(0.5, 103, 0.95).orElseThrow();
        assertThat(ci[0]).isCloseTo(0.3394, within(2e-3));
        assertThat(ci[1]).isCloseTo(0.6321, within(2e-3));
        double[] negative = AtlasStats.correlationInterval(-0.5, 103, 0.95).orElseThrow();
        assertThat(negative[0]).isCloseTo(-ci[1], within(1e-9));
    }

    @Test
    void testCorrelationInterval_shouldBeEmpty_whenSampleTooSmallOrInputUnusable() {
        assertThat(AtlasStats.correlationInterval(0.5, 3, 0.95)).isEmpty();
        assertThat(AtlasStats.correlationInterval(1.0, 50, 0.95)).isEmpty();
        assertThat(AtlasStats.correlationInterval(0.5, 50, 1.0)).isEmpty();
        assertThat(AtlasStats.correlationInterval(0.5, 4, 0.95)).isPresent();
    }

    @Test
    void testInverseNormalCdf_shouldReproduceKnownQuantiles() {
        assertThat(AtlasStats.inverseNormalCdf(0.975)).isCloseTo(1.959964, within(1e-5));
        assertThat(AtlasStats.inverseNormalCdf(0.5)).isCloseTo(0.0, within(1e-9));
        assertThat(AtlasStats.inverseNormalCdf(0.995)).isCloseTo(2.575829, within(1e-5));
        assertThat(AtlasStats.inverseNormalCdf(0.01)).isCloseTo(-2.326348, within(1e-5));
    }

    @Test
    void testBenjaminiHochberg_shouldKeepEverythingUpToTheLargestPassingRank() {
        // m = 5, q = 0.05: thresholds .01 .02 .03 .04 .05 -> ranks 1 and 2 pass, rank 3 (0.031) does not
        double[] p = {0.031, 0.001, 0.2, 0.012, 0.9};
        assertThat(AtlasStats.benjaminiHochberg(p, 0.05)).containsExactly(false, true, false, true, false);
    }

    @Test
    void testBenjaminiHochberg_shouldRescueASmallerRank_whenALargerOneStillPasses() {
        // 0.04 fails its own threshold (2/3 * .05 = .033) but 0.045 passes rank 3 (.05): both are kept
        double[] p = {0.04, 0.045, 0.005};
        assertThat(AtlasStats.benjaminiHochberg(p, 0.05)).containsExactly(true, true, true);
    }

    @Test
    void testBenjaminiHochberg_shouldIgnoreNonFiniteAndHandleEmptyInput() {
        assertThat(AtlasStats.benjaminiHochberg(new double[] {Double.NaN, 0.001}, 0.05)).containsExactly(false, true);
        assertThat(AtlasStats.benjaminiHochberg(new double[0], 0.05)).isEmpty();
        assertThat(AtlasStats.benjaminiHochberg(new double[] {0.5, 0.6}, 0.05)).containsExactly(false, false);
    }

    @Test
    void testMannWhitneyP_shouldBeOne_whenSamplesAreIdenticalOrEmpty() {
        assertThat(AtlasStats.mannWhitneyP(List.of(3.0, 3.0, 3.0, 3.0, 3.0), List.of(3.0, 3.0, 3.0, 3.0, 3.0))).isEqualTo(1.0);
        assertThat(AtlasStats.mannWhitneyP(List.of(1.0, 2.0, 3.0, 4.0, 5.0), List.of(1.0, 2.0, 3.0, 4.0, 5.0)))
            .isCloseTo(1.0, within(1e-6));
        assertThat(AtlasStats.mannWhitneyP(List.of(), List.of(1.0, 2.0))).isEqualTo(1.0);
    }

    @Test
    void testMannWhitneyP_shouldMatchTheKnownValues_whenSamplesAreCompletelySeparated() {
        assertThat(AtlasStats.mannWhitneyP(List.of(6.0, 7.0, 8.0, 9.0, 10.0), List.of(1.0, 2.0, 3.0, 4.0, 5.0)))
            .isCloseTo(0.0122, within(0.002));
        List<Double> low = new ArrayList<>();
        List<Double> high = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            low.add(60.0 + i);
            high.add(70.0 + i);
        }
        assertThat(AtlasStats.mannWhitneyP(high, low)).isLessThan(0.001);
        assertThat(AtlasStats.mannWhitneyP(low, high)).isEqualTo(AtlasStats.mannWhitneyP(high, low));
    }

    @Test
    void testMannWhitneyP_shouldStayFinite_whenValuesAreHeavilyTied() {
        double p = AtlasStats.mannWhitneyP(List.of(1.0, 1.0, 1.0, 1.0, 2.0), List.of(1.0, 1.0, 1.0, 2.0, 2.0));
        assertThat(p).isBetween(0.0, 1.0);
        assertThat(Double.isNaN(p)).isFalse();
    }
}
