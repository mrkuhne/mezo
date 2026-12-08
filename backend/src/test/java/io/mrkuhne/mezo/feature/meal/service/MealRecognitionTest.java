package io.mrkuhne.mezo.feature.meal.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.meal.service.MealRecognition.AmountSource;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.Recognition;
import org.junit.jupiter.api.Test;

class MealRecognitionTest {

    @Test
    void parse_readsStatedAndEstimated() {
        Recognition r = MealRecognition.parse("""
            Here: {"slot":"breakfast","title":"Reggeli","note":null,"items":[
              {"name":"tojás","searchTerms":["tojás","tyúktojás"],"amount":2,"unit":"db","amountSource":"stated",
               "kcal":140,"proteinG":12,"carbsG":1,"fatG":10,"fiberG":0,"sugarG":0,"saltG":0.3,"saturatedFatG":3},
              {"name":"kenyér","amount":60,"unit":"g","amountSource":"estimated",
               "kcal":150,"proteinG":5,"carbsG":28,"fatG":1}]}""");

        assertThat(r.slot()).isEqualTo("breakfast");
        assertThat(r.items()).hasSize(2);
        assertThat(r.items().get(0).amountSource()).isEqualTo(AmountSource.STATED);
        assertThat(r.items().get(0).searchTerms()).containsExactly("tojás", "tyúktojás");
        assertThat(r.items().get(1).amountSource()).isEqualTo(AmountSource.ESTIMATED);
        assertThat(r.items().get(1).searchTerms()).isEmpty();
    }

    @Test
    void systemPrompt_hasNoCatalog() {
        assertThat(MealRecognition.systemPrompt()).doesNotContain("CATALOG", "RECIPES");
        assertThat(MealRecognition.systemPrompt()).contains("saturatedFatG especially");
        assertThat(MealRecognition.systemPromptNeutral()).doesNotContain("Hungarian free text");
    }
}
