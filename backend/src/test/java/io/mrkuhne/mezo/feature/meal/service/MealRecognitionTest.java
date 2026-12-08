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

    @Test
    void hybridPrompt_carriesCatalogThenPersonalList_andTheIdRule() {
        String prompt = MealRecognition.hybridPrompt("PANTRY CATALOG (id | name | brand | serving):\nx | A | - | 100 g\n",
            "PERSONAL LIST (code | name | serving):\n1 | A | 100 g\n", true);

        assertThat(prompt).contains("pantryItemId / recipeId", "NEVER invent or alter an id");
        assertThat(prompt.indexOf("PANTRY CATALOG")).isLessThan(prompt.indexOf("PERSONAL LIST (code"));
        assertThat(MealRecognition.hybridPrompt("", "", false)).doesNotContainIgnoringCase("hungarian");
    }

    @Test
    void parse_readsClaimedIds() {
        var rec = MealRecognition.parse("{\"slot\":\"snack\",\"title\":null,\"note\":null,\"items\":[{\"name\":\"a\","
            + "\"searchTerms\":[],\"amount\":1,\"unit\":\"g\",\"amountSource\":\"stated\",\"kcal\":1,\"proteinG\":0,"
            + "\"carbsG\":0,\"fatG\":0,\"code\":3,\"pantryItemId\":\"abc\",\"recipeId\":\"\"}]}");
        assertThat(rec.items().getFirst().code()).isEqualTo(3);
        assertThat(rec.items().getFirst().pantryItemId()).isEqualTo("abc");
        assertThat(rec.items().getFirst().recipeId()).isNull();
    }
}
