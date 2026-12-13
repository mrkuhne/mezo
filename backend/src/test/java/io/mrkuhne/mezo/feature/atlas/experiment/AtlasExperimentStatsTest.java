package io.mrkuhne.mezo.feature.atlas.experiment;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;

import java.util.List;
import org.junit.jupiter.api.Test;

/** The verdict rules and Cliff's delta, against hand-computed answers. */
class AtlasExperimentStatsTest {

    private static final double NEG = 0.147;

    private static String verdict(boolean running, boolean aborted, double adherence, int nb, int nd, Double delta, Double diff, String dir) {
        return verdict(running, aborted, adherence, nb, nd, delta, diff, dir, 0.001);
    }

    private static String verdict(boolean running, boolean aborted, double adherence, int nb, int nd, Double delta, Double diff, String dir, double p) {
        return ExperimentStats.verdict(running, aborted, adherence, nb, nd, delta, diff, dir, 5, 0.7, NEG, p, 0.05);
    }

    @Test
    void testCliffsDelta_shouldMatchTheHandComputedValues() {
        // all during values above all baseline values -> +1; fully below -> -1; interleaved 1,3 vs 2,4 -> (1-3)/4 = -0.5... (during 2,4 vs baseline 1,3: wins 3, losses 1)
        assertThat(ExperimentStats.cliffsDelta(List.of(5.0, 6.0), List.of(1.0, 2.0))).isEqualTo(1.0);
        assertThat(ExperimentStats.cliffsDelta(List.of(1.0, 2.0), List.of(5.0, 6.0))).isEqualTo(-1.0);
        assertThat(ExperimentStats.cliffsDelta(List.of(2.0, 4.0), List.of(1.0, 3.0))).isCloseTo(0.5, within(1e-9));
        assertThat(ExperimentStats.cliffsDelta(List.of(2.0, 2.0), List.of(2.0, 2.0))).isEqualTo(0.0);
        assertThat(ExperimentStats.cliffsDelta(List.of(), List.of(1.0))).isNull();
    }

    @Test
    void testMagnitude_shouldUseTheEffectBands() {
        assertThat(ExperimentStats.magnitude(0.1, NEG)).isEqualTo("negligible");
        assertThat(ExperimentStats.magnitude(-0.2, NEG)).isEqualTo("small");
        assertThat(ExperimentStats.magnitude(0.4, NEG)).isEqualTo("medium");
        assertThat(ExperimentStats.magnitude(-0.9, NEG)).isEqualTo("large");
        assertThat(ExperimentStats.magnitude(null, NEG)).isEqualTo("unknown");
    }

    @Test
    void testVerdict_shouldApplyEveryRuleInOrder() {
        assertThat(verdict(true, false, 1.0, 10, 3, 0.9, 5.0, "up")).isEqualTo("running");
        assertThat(verdict(false, true, 1.0, 10, 10, 0.9, 5.0, "up")).isEqualTo("aborted");
        assertThat(verdict(false, false, 0.5, 10, 10, 0.9, 5.0, "up")).isEqualTo("not_followed");
        assertThat(verdict(false, false, 1.0, 10, 4, 0.9, 5.0, "up")).isEqualTo("insufficient_data");
        assertThat(verdict(false, false, 1.0, 3, 10, 0.9, 5.0, "up")).isEqualTo("insufficient_data");
        assertThat(verdict(false, false, 1.0, 10, 10, null, null, "up")).isEqualTo("inconclusive");
        assertThat(verdict(false, false, 1.0, 10, 10, 0.05, 0.1, "up")).isEqualTo("no_change");
        assertThat(verdict(false, false, 1.0, 10, 10, 0.4, -2.0, "up")).isEqualTo("inconclusive"); // the means contradict the ranks
        assertThat(verdict(false, false, 1.0, 10, 10, 0.6, 3.0, "up")).isEqualTo("supported");
        assertThat(verdict(false, false, 1.0, 10, 10, -0.6, -3.0, "down")).isEqualTo("supported");
        assertThat(verdict(false, false, 1.0, 10, 10, -0.6, -3.0, "up")).isEqualTo("not_supported");
        assertThat(verdict(false, false, 0.7, 10, 10, 0.6, 3.0, "up")).isEqualTo("supported"); // exactly the minimum counts as followed
    }

    @Test
    void testVerdict_shouldBeInconclusive_whenThePValueIsNotBelowAlpha() {
        assertThat(verdict(false, false, 1.0, 10, 10, 0.6, 3.0, "up", 0.2)).isEqualTo("inconclusive");
        assertThat(verdict(false, false, 1.0, 10, 10, -0.6, -3.0, "up", 0.05)).isEqualTo("inconclusive"); // exactly alpha is not below
        assertThat(verdict(false, false, 1.0, 10, 10, -0.6, -3.0, "up", 0.049)).isEqualTo("not_supported");
        assertThat(verdict(false, false, 1.0, 10, 10, 0.05, 0.1, "up", 0.9)).isEqualTo("no_change"); // a negligible effect stays no_change
        assertThat(verdict(false, false, 1.0, 10, 4, 0.9, 5.0, "up", 0.2)).isEqualTo("insufficient_data");
    }

    @Test
    void testWithoutOutliers_shouldDropTheExtremeDay() {
        List<Double> values = List.of(10.0, 11.0, 10.5, 9.5, 10.2, 10.8, 9.9, 60.0);
        assertThat(ExperimentStats.withoutOutliers(values)).doesNotContain(60.0).hasSize(7);
        assertThat(ExperimentStats.withoutOutliers(List.of(1.0, 2.0, 3.0))).hasSize(3);
    }
}
