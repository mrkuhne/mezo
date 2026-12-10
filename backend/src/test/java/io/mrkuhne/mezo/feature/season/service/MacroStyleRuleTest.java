package io.mrkuhne.mezo.feature.season.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.api.Test;

/** The Rutin's macro style recommendation and protein base (mezo-r36n9.339). */
class MacroStyleRuleTest {

    @Test
    void testRecommend_shouldPickSportsStyle_whenThreeIntenseSportDays() {
        assertThat(MacroStyleRule.recommend("cut", 4, 3, 3).style()).isEqualTo("high_carb");
        assertThat(MacroStyleRule.recommend("maintain", 0, 0, 5).style()).isEqualTo("high_carb");
    }

    @Test
    void testRecommend_shouldPickHighProtein_whenCuttingWithGym() {
        MacroStyleRule.Recommendation r = MacroStyleRule.recommend("cut", 3, 1, 2);
        assertThat(r.style()).isEqualTo("high_protein");
        assertThat(r.reasons()).containsExactly("CUT_WITH_GYM");
    }

    @Test
    void testRecommend_shouldPickHighProtein_whenBuildingFourGymDays() {
        assertThat(MacroStyleRule.recommend("lean_bulk", 4, 0, 0).style()).isEqualTo("high_protein");
        assertThat(MacroStyleRule.recommend("bulk", 3, 0, 0).style()).isEqualTo("balanced");
    }

    @Test
    void testRecommend_shouldFallBackToBalanced_andNeverKeto() {
        for (String goal : List.of("cut", "maintain", "lean_bulk", "bulk")) {
            for (int gym = 0; gym <= 6; gym++) {
                String style = MacroStyleRule.recommend(goal, gym, 0, 0).style();
                assertThat(style).isNotIn("keto", "low_carb");
            }
        }
        assertThat(MacroStyleRule.recommend("maintain", 2, 0, 1).style()).isEqualTo("balanced");
    }

    @Test
    void testProteinGkgX10_shouldFollowGoalAndTraining() {
        assertThat(MacroStyleRule.proteinGkgX10("cut", 4, 0, "balanced")).isEqualTo(24);
        assertThat(MacroStyleRule.proteinGkgX10("maintain", 2, 0, "balanced")).isEqualTo(18);
        assertThat(MacroStyleRule.proteinGkgX10("maintain", 0, 2, "balanced")).isEqualTo(16);
        assertThat(MacroStyleRule.proteinGkgX10("cut", 4, 0, "high_protein")).isEqualTo(26);   // 2.4 + 0.3 → cap 2.6
        assertThat(MacroStyleRule.proteinGkgX10("lean_bulk", 3, 0, "high_protein")).isEqualTo(25);
    }
}
