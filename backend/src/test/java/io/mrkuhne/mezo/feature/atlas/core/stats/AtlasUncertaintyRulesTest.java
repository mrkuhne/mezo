package io.mrkuhne.mezo.feature.atlas.core.stats;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.config.AtlasProperties;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;

class AtlasUncertaintyRulesTest {

    private final UncertaintyRules rules = new UncertaintyRules(new AtlasProperties(
        new AtlasProperties.Routing(Map.of()), new AtlasProperties.Inference(1, 60000),
        new AtlasProperties.Uncertainty(8, 0.5, 21, 0.8), new AtlasProperties.Blocks(12, 1200),
        new AtlasProperties.Events(100)));

    @Test
    void testOf_shouldBeInsufficient_whenBelowMinSample() {
        AtlasUncertainty u = rules.of(7, 1.0);
        assertThat(u.getLevel()).isEqualTo("insufficient");
        assertThat(u.getReasons()).contains("small_sample");
        assertThat(u.getSampleSize()).isEqualTo(7);
    }

    @Test
    void testOf_shouldBeHigh_whenCoverageBelowLowCoverage() {
        AtlasUncertainty u = rules.of(30, 0.4);
        assertThat(u.getLevel()).isEqualTo("high");
        assertThat(u.getReasons()).containsExactly("low_coverage");
    }

    @Test
    void testOf_shouldBeLow_whenSolidSampleAndSolidCoverage() {
        AtlasUncertainty u = rules.of(21, 0.8);
        assertThat(u.getLevel()).isEqualTo("low");
        assertThat(u.getReasons()).isEmpty();
        assertThat(u.getCoverage()).isEqualByComparingTo("0.80");
    }

    @Test
    void testOf_shouldBeModerate_andNameWhy_whenInBetween() {
        AtlasUncertainty u = rules.of(12, 0.7, "self_reported", "self_reported", " ");
        assertThat(u.getLevel()).isEqualTo("moderate");
        assertThat(u.getReasons()).containsExactly("small_sample", "low_coverage", "self_reported");
    }

    @Test
    void testOf_shouldClampCoverage_whenOutOfRangeOrNaN() {
        assertThat(rules.of(30, 7.0).getCoverage()).isEqualByComparingTo("1.00");
        assertThat(rules.of(30, Double.NaN).getLevel()).isEqualTo("high");
    }

    @Test
    void testWorst_shouldReturnTheLeastCertain() {
        AtlasUncertainty low = rules.of(30, 1.0);
        AtlasUncertainty moderate = rules.of(12, 0.7);
        AtlasUncertainty high = rules.of(30, 0.4);
        AtlasUncertainty insufficient = rules.of(2, 1.0);
        assertThat(rules.worst(List.of(low, moderate)).getLevel()).isEqualTo("moderate");
        assertThat(rules.worst(List.of(high, moderate, low)).getLevel()).isEqualTo("high");
        assertThat(rules.worst(List.of(low, insufficient, high)).getLevel()).isEqualTo("insufficient");
    }

    @Test
    void testWorst_shouldBeInsufficient_whenNothingToRate() {
        assertThat(rules.worst(List.of()).getLevel()).isEqualTo("insufficient");
        assertThat(rules.worst(null).getLevel()).isEqualTo("insufficient");
    }
}
