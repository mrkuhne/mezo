package io.mrkuhne.mezo.feature.recipe.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson.Dimension;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson.MacroDetail;
import java.math.BigDecimal;
import java.util.Arrays;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The engine facts the prose model may rely on instead of guessing (mezo-r36n9.225). */
class RecipeProseHintsTest {

    private static final List<String> PLANTS = List.of("vegetables", "fruits", "grains", "legumes", "nuts_seeds");

    @Test
    void testOf_shouldSayMacroDirections_withATwoPointTolerance() {
        Dimension macro = dim("macro", "0.55", "0.23", "x", new MacroDetail(bd("20"), bd("45"), bd("49"),
            "~27%", "~47%", "~26%", bd("33"), null, null));

        assertThat(RecipeProseHints.of(List.of(macro), List.of(), PLANTS))
            .contains("IRÁNY macro: fehérje a cél alatt · szénhidrát a célon · zsír a cél felett\n");
    }

    @Test
    void testOf_shouldCountTheSameCategoryOnce_andListTheMissingOnes() {
        String hints = RecipeProseHints.of(List.of(dim("plant_diversity", "0.67", "0.08", "x", null)),
            Arrays.asList("grains", "vegetables", "vegetables", null, "meat"), PLANTS);

        assertThat(hints).contains("KATEGÓRIÁK: megvan: zöldség, gabona | hiányzik: gyümölcs, hüvelyes, olajos mag\n");
    }

    @Test
    void testOf_shouldOfferOnlyTheWeakLiveDimensions_byWhatTheyCostTheScore() {
        String hints = RecipeProseHints.of(List.of(
            dim("macro", "0.55", "0.23", "x", null), dim("micro", "0.69", "0.10", "x", null),
            dim("who", "1.00", "0.10", "x", null), dim("fat_quality", "0.00", "0.00", "nincs adat", null),
            dim("plant_diversity", "0.33", "0.08", "x", null), dim("nova", "0.84", "0.19", "x", null)),
            List.of(), PLANTS);

        assertThat(hints).contains("ERŐS: who (who)\n", "LEGGYENGÉBB: plant_diversity (plant_diversity)\n",
            "JAVÍTANDÓ: macro (macro), plant_diversity (plant_diversity), micro (micro)\n");
    }

    @Test
    void testOf_shouldSayNothingToFix_whenEveryDimensionIsStrong() {
        assertThat(RecipeProseHints.of(List.of(dim("who", "0.95", "0.10", "x", null)), List.of(), PLANTS))
            .contains("LEGGYENGÉBB: nincs\n", "JAVÍTANDÓ: nincs\n").doesNotContain("KATEGÓRIÁK");
    }

    @Test
    void testOf_shouldSayWhichWayThePortionShouldMove() {
        assertThat(RecipeProseHints.of(List.of(dim("portion", "0.74", "0.13",
            "Reggeli kerete: egy adag ennek 34%-a.", null)), List.of(), PLANTS)).contains("portion (portion) → nagyobb adag\n");
        assertThat(RecipeProseHints.of(List.of(dim("portion", "0.40", "0.13",
            "Vacsora kerete: egy adag ennek 170%-a.", null)), List.of(), PLANTS)).contains("portion (portion) → kisebb adag\n");
    }

    private static Dimension dim(String id, String score, String weight, String detail, MacroDetail macro) {
        return new Dimension(id, id, bd(weight), bd(score), null, detail, macro, null, null, null, null, null, null);
    }

    private static BigDecimal bd(String v) {
        return new BigDecimal(v);
    }


    @Test
    void testOf_shouldNameHowFillingTheDishIs() {
        assertThat(RecipeProseHints.of(List.of(dim("energy_density", "1.00", "0.06", "x", null)), List.of(), PLANTS))
            .contains("LAKTATÓSSÁG: laktató");
        assertThat(RecipeProseHints.of(List.of(dim("energy_density", "0.63", "0.06", "x", null)), List.of(), PLANTS))
            .contains("LAKTATÓSSÁG: közepes");
        assertThat(RecipeProseHints.of(List.of(dim("energy_density", "0.10", "0.06", "x", null)), List.of(), PLANTS))
            .contains("LAKTATÓSSÁG: tömény");
    }
}
