package io.mrkuhne.mezo.feature.meal.kaja;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.meal.service.kaja.FoodComposition;
import org.junit.jupiter.api.Test;

/** The bundled USDA SR Legacy subset with Hungarian aliases (step 2, plan Task 9). */
class CompositionMatcherTest {

    private static final FoodComposition TABLE = FoodComposition.load();

    @Test
    void aliasMatchesAWordAtTheStart() {
        assertThat(TABLE.match("Csirkemell grillezve")).hasValueSatisfying(f -> {
            assertThat(f.nameEn()).startsWith("Chicken, broilers or fryers, breast");
            assertThat(f.per100().get("potassium")).isEqualTo(256.0);
        });
        assertThat(TABLE.match("grillezett csirkemellel")).isPresent();
    }

    @Test
    void longestAliasWins() {
        assertThat(TABLE.match("Teljes kiőrlésű kenyér")).hasValueSatisfying(f ->
            assertThat(f.tags()).contains("wholegrain"));
    }

    @Test
    void unknownIsEmpty() {
        assertThat(TABLE.match("ismeretlen étel")).isEmpty();
        assertThat(TABLE.match("")).isEmpty();
        assertThat(TABLE.match(null)).isEmpty();
    }

    /** Step-2 review I-2: short aliases match whole words only; a dish of two foods is not one of them. */
    @Test
    void shortAliasesNeedTheWholeWord() {
        assertThat(TABLE.match("zabtej")).isEmpty();
        assertThat(TABLE.match("babapiskóta")).isEmpty();
        assertThat(TABLE.match("borjúpörkölt")).isEmpty();
        assertThat(TABLE.match("májkrém")).isEmpty();
        assertThat(TABLE.match("diós bejgli")).isEmpty();
        assertThat(TABLE.match("almás pite")).isEmpty();
        assertThat(TABLE.match("Vajtök krémleves").orElseThrow().tags()).contains("veg");
    }

    @Test
    void aDishOfTwoFoodsMatchesNeither() {
        assertThat(TABLE.match("sonkás pizza")).isEmpty();
        assertThat(TABLE.match("kolbászos lecsó")).isEmpty();
        assertThat(TABLE.match("csirkemell")).isPresent(); // csirke inside csirkemell is the same word, not a dish
    }

    @Test
    void juiceAndGyrosCarryNoFlatteringOrPunishingTag() {
        assertThat(TABLE.match("narancslé").orElseThrow().tags()).doesNotContain("fruit");
        assertThat(TABLE.match("gyros").orElseThrow().tags()).doesNotContain("fried");
    }

    @Test
    void tagsComeFromTheSeed() {
        assertThat(TABLE.match("Lazac").orElseThrow().tags()).contains("omega3");
        assertThat(TABLE.match("Sonka").orElseThrow().tags()).contains("processed_meat");
        assertThat(TABLE.match("alma").orElseThrow().tags()).contains("fruit");
    }
}
