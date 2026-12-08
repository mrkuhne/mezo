package io.mrkuhne.mezo.feature.meal;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.MealAiDraftAlternative;
import io.mrkuhne.mezo.api.dto.MealAiDraftItem;
import io.mrkuhne.mezo.api.dto.MealAiDraftResponse;
import io.mrkuhne.mezo.feature.meal.service.MealAiDraftService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeEntity;
import io.mrkuhne.mezo.feature.recipe.mapper.RecipeMapper;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.PantryCatalogPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.RecipePopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;

/**
 * Full AI meal-draft pipeline against the deterministic {@code FakeCompanionLlm} (mezo-78rn).
 * The {@code [fake-meal:{json}]} sentinel in the user text is echoed verbatim by the fake, so
 * these ITs drive canned LLM answers through the real parse → catalog-match → demotion →
 * confidence path. {@code @ActiveProfiles("companion-fake")} merges with the base {@code demodata}.
 */
@ActiveProfiles("companion-fake")
class MealAiDraftServiceIT extends AbstractIntegrationTest {

    private static final String OWNER_EMAIL = "meal-ai-owner@test.local";

    @Autowired
    private MealAiDraftService service;

    @Autowired
    private PantryItemPopulator pantryItemPopulator;

    @Autowired
    private RecipePopulator recipePopulator;

    @Autowired
    private RecipeMapper recipeMapper;

    @Autowired
    private DatabasePopulator databasePopulator;

    @Autowired
    private PantryCatalogPopulator catalogPopulator;

    @Autowired
    private PantryItemRepository pantryItemRepository;

    @Test
    void testDraft_shouldMatchAnotherUsersCatalogDefinition_andCreateMyShelfRow() {
        UUID anna = databasePopulator.populateUser("meal-ai-anna@test.local");
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryCatalogEntity def = catalogPopulator.createFoodDefinition(anna, "Kölesgolyó", null); // per 100 g, 110 kcal
        assertThat(pantryItemRepository.findByCreatedByAndDeletedFalseOrderByNameAsc(owner)).isEmpty();

        String json = """
            {"slot":"snack","title":null,"note":null,"items":[
              {"name":"kölesgolyó","amount":40,"unit":"g",
               "kcal":999,"proteinG":1,"carbsG":1,"fatG":1}
            ]}""";
        MealAiDraftResponse res = service.draft(owner, LocalDate.now(), "[fake-meal:" + json + "]", null);

        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("pantry");
        assertThat(line.getKcal()).isEqualByComparingTo("110");          // the catalog's numbers, not 999
        var mine = pantryItemRepository.findByCreatedByAndDeletedFalseOrderByNameAsc(owner);
        assertThat(mine).hasSize(1);                                       // auto-added from the catalog
        assertThat(mine.getFirst().getCatalog().getId()).isEqualTo(def.getId());
        assertThat(line.getPantryItemId()).isEqualTo(mine.getFirst().getId()); // MY row, resolvable by MealService.create
    }

    @Test
    void testDraft_shouldMatchPantryAndEstimate_whenSentinelCarriesBoth() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity pantry = pantryItemPopulator.createFood(owner, "Zabpehely", LocalDate.now().plusDays(30));

        String json = """
            {"slot":"breakfast","title":"Reggeli","note":null,"items":[
              {"name":"Zabpehely","amount":60,"unit":"g","amountSource":"stated",
               "kcal":220,"proteinG":8,"carbsG":38,"fatG":4},
              {"name":"Latte","amount":1,"unit":"db",
               "kcal":120,"proteinG":6,"carbsG":10,"fatG":6}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "zabpehely és latte [fake-meal:" + json + "]", null);

        assertThat(res.getSlot()).isEqualTo("breakfast");
        assertThat(res.getItems()).hasSize(2);

        MealAiDraftItem matched = res.getItems().getFirst();
        assertThat(matched.getSource()).isEqualTo("pantry");
        assertThat(matched.getPantryItemId()).isEqualTo(pantry.getId());
        // macros come from the DB row, NOT the LLM numbers above (kcal 220 vs the row's 110):
        assertThat(matched.getKcal()).isEqualByComparingTo(pantry.getCatalog().getKcal());
        assertThat(matched.getConfidence()).isEqualByComparingTo("1.0");
        assertThat(matched.getNeedsReview()).isFalse();

        MealAiDraftItem estimate = res.getItems().get(1);
        assertThat(estimate.getSource()).isEqualTo("estimate");
        assertThat(estimate.getKcal()).isEqualByComparingTo("120");
        assertThat(estimate.getPer()).isEqualByComparingTo("1"); // per = amount for estimates
    }

    @Test
    void testDraft_shouldMatchRecipe_whenSentinelCarriesRealRecipeId() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        // The recipe's lines FK-reference a real pantry item (RESTRICT); seed it first.
        PantryItemEntity ingredient = pantryItemPopulator.createFood(owner, "Túró", LocalDate.now().plusDays(10));
        RecipeEntity recipe = recipePopulator.createRecipe(owner, ingredient.getId());

        // Expected per-serving kcal is derived from the DB-seeded recipe the SAME way MealService's
        // recipe arm does (whole rollup ÷ servings, scale 6 HALF_UP) — NOT from the sentinel's 999.
        BigDecimal wholeKcal = recipeMapper.toResponse(recipe).getMacros().getKcal();
        BigDecimal expectedPerServing =
                wholeKcal.divide(BigDecimal.valueOf(recipe.getServings()), 6, RoundingMode.HALF_UP);

        String json = """
            {"slot":"lunch","title":"Ebéd","note":null,"items":[
              {"name":"Túrós tál","amount":1,"unit":"adag","amountSource":"stated",
               "kcal":999,"proteinG":1,"carbsG":1,"fatG":1}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "túrós tál [fake-meal:" + json + "]", null);

        assertThat(res.getItems()).hasSize(1);
        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("recipe");
        assertThat(line.getRecipeId()).isEqualTo(recipe.getId());
        assertThat(line.getPantryItemId()).isNull();
        assertThat(line.getName()).isEqualTo(recipe.getName());
        assertThat(line.getAmountBasis()).isEqualTo("stated");
        assertThat(line.getPer()).isEqualByComparingTo("1");
        assertThat(line.getBasisUnit()).isEqualTo("adag");
        assertThat(line.getUnit()).isEqualTo("adag");
        // macros come from the recipe's per-serving rollup (DB), NOT the sentinel's kcal 999:
        assertThat(line.getKcal()).isEqualByComparingTo(expectedPerServing);
        assertThat(line.getKcal()).isEqualByComparingTo("148.5"); // 297 whole ÷ 2 servings
        assertThat(line.getConfidence()).isEqualByComparingTo("1.0");
        assertThat(line.getNeedsReview()).isFalse();
    }

    @Test
    void testDraft_shouldStayEstimate_whenNothingOnTheShelfMatches() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        String json = """
            {"slot":"lunch","title":null,"note":null,"items":[
              {"name":"Zzyzx pite","amount":1,"unit":"db",
               "kcal":450,"proteinG":28,"carbsG":40,"fatG":18}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "[fake-meal:" + json + "]", null);

        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("estimate");
        assertThat(line.getPantryItemId()).isNull();
        assertThat(line.getNeedsReview()).isFalse(); // consistent macros, nothing demoted
        assertThat(line.getSaidName()).isEqualTo("Zzyzx pite");
        assertThat(line.getAlternatives()).isEmpty();
    }

    @Test
    void draft_nothingRecognized_givesEmptyItems() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "[fake-meal:{\"slot\":\"snack\",\"title\":null,\"note\":null,\"items\":[]}]", null);
        assertThat(res.getItems()).isEmpty();
    }

    @Test
    void testDraft_should502_whenAnswerUnparseable() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        // no sentinel -> fake echoes the prompt -> unparseable
        assertThatThrownBy(() -> service.draft(owner, LocalDate.now(), "csak szöveg", null))
                .isInstanceOf(SystemRuntimeErrorException.class)
                .satisfies(ex -> assertThat(((SystemRuntimeErrorException) ex).getStatus())
                        .isEqualTo(HttpStatus.BAD_GATEWAY));
    }

    @Test
    void testDraft_shouldFlagNeedsReview_whenAtwaterInconsistent() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        String json = """
            {"slot":"dinner","title":null,"note":null,"items":[
              {"name":"Gyanús kaja","amount":1,"unit":"db",
               "kcal":900,"proteinG":28,"carbsG":40,"fatG":18}
            ]}""";
        MealAiDraftResponse res = service.draft(owner, LocalDate.now(), "[fake-meal:" + json + "]", null);
        assertThat(res.getItems().getFirst().getConfidence()).isEqualByComparingTo("0.6");
        assertThat(res.getItems().getFirst().getNeedsReview()).isTrue(); // <= threshold, boundary-INCLUSIVE
    }

    @Test
    void testDraft_shouldMatchPantryByName_whenLlmLeftTheIdNull() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity pantry = pantryItemPopulator.createFood(owner, "Zabpehely", LocalDate.now().plusDays(30));

        // The LLM recognized the food but did NOT link it — the deterministic index must.
        String json = """
            {"slot":"breakfast","title":"Reggeli","note":null,"items":[
              {"name":"zabpehely","amount":60,"unit":"g",
               "kcal":220,"proteinG":8,"carbsG":38,"fatG":4}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "[fake-meal:" + json + "]", null);

        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("pantry");
        assertThat(line.getPantryItemId()).isEqualTo(pantry.getId());
        assertThat(line.getName()).isEqualTo(pantry.getCatalog().getName());          // DB name, not the LLM's casing
        assertThat(line.getKcal()).isEqualByComparingTo(pantry.getCatalog().getKcal()); // DB macros, not the LLM's 220
        assertThat(line.getAmount()).isEqualByComparingTo("60");           // the draft's own portion
        assertThat(line.getBasisUnit()).isEqualTo("g");
        assertThat(line.getNeedsReview()).isFalse();                       // a clear match is not flagged
        assertThat(line.getAmountBasis()).isEqualTo("estimated");
        assertThat(line.getSaidName()).isEqualTo("zabpehely");
    }

    @Test
    void testDraft_shouldStayEstimate_whenNameMatchesButUnitDisagrees() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        pantryItemPopulator.createFood(owner, "Zabpehely", LocalDate.now().plusDays(30)); // serving: g

        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"name":"Zabpehely","amount":1,"unit":"db",
               "kcal":220,"proteinG":8,"carbsG":38,"fatG":4}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "[fake-meal:" + json + "]", null);

        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("estimate");
        assertThat(line.getPantryItemId()).isNull();
        assertThat(line.getKcal()).isEqualByComparingTo("220"); // the LLM's own numbers
    }

    /**
     * mezo-6ezjv: gpt-5.6-luna reads the catalog's "serving: 100 g" as a UNIT and answers amount
     * in SERVINGS ({@code amount:1.5, unit:"100 g"} for a 150 g apple). The pantry arm must
     * convert that back to the basis unit instead of stamping "g" on the serving count.
     */
    @Test
    void testDraft_shouldConvertServingsToBasis_whenUnitIsTheRowsServingExpression() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity pantry = pantryItemPopulator.createFood(owner, "Zabpehely", LocalDate.now().plusDays(30));

        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"name":"Zabpehely","amount":1.5,"unit":"100 g",
               "kcal":78,"proteinG":0.4,"carbsG":20.7,"fatG":0.3},
              {"name":"Zabpehely","amount":0.75,"unit":"100g",
               "kcal":46,"proteinG":0.8,"carbsG":11,"fatG":0.4}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "[fake-meal:" + json + "]", null);

        assertThat(res.getItems()).hasSize(2);
        MealAiDraftItem spaced = res.getItems().getFirst();
        assertThat(spaced.getSource()).isEqualTo("pantry");
        assertThat(spaced.getAmount()).isEqualByComparingTo("150");   // 1.5 servings × 100 g
        assertThat(spaced.getUnit()).isEqualTo("g");
        assertThat(spaced.getKcal()).isEqualByComparingTo(pantry.getCatalog().getKcal());
        assertThat(spaced.getNeedsReview()).isFalse();                // deterministic conversion

        MealAiDraftItem unspaced = res.getItems().get(1);
        assertThat(unspaced.getAmount()).isEqualByComparingTo("75");  // "100g" reads the same
        assertThat(unspaced.getSource()).isEqualTo("pantry");
    }

    /** mezo-6ezjv defense: an id-matched line whose unit genuinely disagrees with the row's
     *  serving basis keeps the LLM's own portion macros instead of mislabeling the amount. */
    @Test
    void testDraft_shouldDemoteToEstimate_whenIdMatchedUnitDisagrees() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity pantry = pantryItemPopulator.createFood(owner, "Alma", LocalDate.now().plusDays(30)); // serving: 100 g

        String json = """
            {"slot":"snack","title":null,"note":null,"items":[
              {"name":"Alma","amount":1,"unit":"db",
               "kcal":78,"proteinG":0.4,"carbsG":20.7,"fatG":0.3}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "[fake-meal:" + json + "]", null);

        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("estimate");
        assertThat(line.getPantryItemId()).isNull();
        assertThat(line.getKcal()).isEqualByComparingTo("78");   // the LLM's portion estimate
        assertThat(line.getUnit()).isEqualTo("db");
        assertThat(line.getNeedsReview()).isTrue();
    }

    /** Unit synonyms ("gramm") and a blank unit both keep today's trusted-amount behavior. */
    @Test
    void testDraft_shouldTrustAmount_whenUnitAgreesOrIsBlank() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity pantry = pantryItemPopulator.createFood(owner, "Zabpehely", LocalDate.now().plusDays(30));

        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"name":"Zabpehely","amount":60,"unit":"gramm",
               "kcal":220,"proteinG":8,"carbsG":38,"fatG":4},
              {"name":"Zabpehely","amount":40,"unit":"",
               "kcal":150,"proteinG":5,"carbsG":25,"fatG":3}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "[fake-meal:" + json + "]", null);

        assertThat(res.getItems()).hasSize(2);
        assertThat(res.getItems().getFirst().getSource()).isEqualTo("pantry");
        assertThat(res.getItems().getFirst().getAmount()).isEqualByComparingTo("60");
        assertThat(res.getItems().getFirst().getNeedsReview()).isFalse();
        assertThat(res.getItems().get(1).getSource()).isEqualTo("pantry");
        assertThat(res.getItems().get(1).getAmount()).isEqualByComparingTo("40");
    }

    @Test
    void testDraft_shouldIgnoreModelIds_andMatchByName() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity pantry = pantryItemPopulator.createFood(owner, "Zabpehely", LocalDate.now().plusDays(30));

        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"pantryItemId":"00000000-0000-0000-0000-00000000dead","name":"Zabpehely","amount":60,"unit":"g",
               "kcal":220,"proteinG":8,"carbsG":38,"fatG":4}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(),
                "[fake-meal:" + json + "]", null);

        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("pantry"); // the stray id is not even read
        assertThat(line.getPantryItemId()).isEqualTo(pantry.getId());
        assertThat(line.getKcal()).isEqualByComparingTo(pantry.getCatalog().getKcal());
        assertThat(line.getNeedsReview()).isFalse();
    }

    @Test
    void draft_emptyPantry_givesEstimates() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        String json = """
            {"slot":"lunch","title":"Ebéd","note":null,"items":[
              {"name":"Gulyásleves","searchTerms":["leves"],"amount":350,"unit":"ml","amountSource":"estimated",
               "kcal":280,"proteinG":16,"carbsG":22,"fatG":13},
              {"name":"Kenyér","searchTerms":[],"amount":2,"unit":"szelet","amountSource":"stated",
               "kcal":160,"proteinG":5,"carbsG":30,"fatG":2}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(), "[fake-meal:" + json + "]", null);

        assertThat(res.getItems()).hasSize(2);
        assertThat(res.getItems()).allSatisfy(i -> {
            assertThat(i.getSource()).isEqualTo("estimate");
            assertThat(i.getPantryItemId()).isNull();
            assertThat(i.getAlternatives()).isEmpty();
        });
        assertThat(res.getItems().getFirst().getAmountBasis()).isEqualTo("estimated");
        assertThat(res.getItems().get(1).getAmountBasis()).isEqualTo("stated");
        assertThat(res.getItems().get(1).getSaidName()).isEqualTo("Kenyér");
    }

    @Test
    void draft_uncertainLine_carriesAlternatives() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity rye = pantryItemPopulator.createFood(owner, "Kenyér rozs", LocalDate.now().plusDays(5));
        PantryItemEntity white = pantryItemPopulator.createFood(owner, "Kenyér fehér", LocalDate.now().plusDays(5));

        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"name":"kenyér","searchTerms":[],"amount":60,"unit":"g","amountSource":"stated",
               "kcal":150,"proteinG":5,"carbsG":28,"fatG":2}
            ]}""";

        MealAiDraftResponse res = service.draft(owner, LocalDate.now(), "[fake-meal:" + json + "]", null);

        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("pantry");
        assertThat(line.getNeedsReview()).isTrue();
        assertThat(line.getConfidence()).isLessThanOrEqualTo(new BigDecimal("0.5"));
        assertThat(line.getAmount()).isEqualByComparingTo("60");
        assertThat(line.getAlternatives()).hasSize(2);
        MealAiDraftAlternative other = line.getAlternatives().getFirst();
        assertThat(other.getPantryItemId()).isIn(rye.getId(), white.getId()).isNotEqualTo(line.getPantryItemId());
        assertThat(other.getKcal()).isEqualByComparingTo("110");
        MealAiDraftAlternative estimate = line.getAlternatives().getLast(); // "none of these" — the model's own estimate
        assertThat(estimate.getPantryItemId()).isNull();
        assertThat(estimate.getRecipeId()).isNull();
        assertThat(estimate.getKcal()).isEqualByComparingTo("150");
    }

    @Autowired
    private io.mrkuhne.mezo.support.populator.MealPopulator mealPopulator;

    @Test
    void personalCode_mapsToShelfItem() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity usual = pantryItemPopulator.createFood(owner, "Teljes kiőrlésű pehely", LocalDate.now().plusDays(30));
        mealPopulator.createPantryMeal(owner, usual, LocalDate.now().minusDays(1)); // he logs it, so it is on his list: code 1

        // The said word shares nothing with the shelf name; only the code can resolve it.
        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"name":"zabkása","searchTerms":[],"amount":50,"unit":"g","amountSource":"stated","code":1,
               "kcal":190,"proteinG":7,"carbsG":32,"fatG":3}
            ]}""";
        MealAiDraftResponse res = service.draft(owner, LocalDate.now(), "[fake-meal:" + json + "]", null);

        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("pantry");
        assertThat(line.getPantryItemId()).isEqualTo(usual.getId());
        assertThat(line.getNeedsReview()).isFalse();
        assertThat(line.getAlternatives()).isEmpty();
        assertThat(line.getAmount()).isEqualByComparingTo("50");
    }

    @Test
    void unknownCode_fallsBackToMatcher() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity pantry = pantryItemPopulator.createFood(owner, "Zabpehely", LocalDate.now().plusDays(30));

        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"name":"zabpehely","searchTerms":[],"amount":60,"unit":"g","amountSource":"stated","code":99,
               "kcal":220,"proteinG":8,"carbsG":38,"fatG":4}
            ]}""";
        MealAiDraftResponse res = service.draft(owner, LocalDate.now(), "[fake-meal:" + json + "]", null);

        assertThat(res.getItems().getFirst().getPantryItemId()).isEqualTo(pantry.getId()); // by name, the code was ignored
    }

    @Test
    void hybrid_validId_isUsed() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity pantry = pantryItemPopulator.createFood(owner, "Teljes kiőrlésű pehely", LocalDate.now().plusDays(30));

        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"name":"zabkása","searchTerms":[],"amount":70,"unit":"g","amountSource":"stated","code":null,
               "pantryItemId":"%s","recipeId":null,"kcal":250,"proteinG":9,"carbsG":40,"fatG":5}
            ]}""".formatted(pantry.getId());
        MealAiDraftResponse res = service.draft(owner, LocalDate.now(), "[fake-meal:" + json + "]", null);

        MealAiDraftItem line = res.getItems().getFirst();
        assertThat(line.getSource()).isEqualTo("pantry");
        assertThat(line.getPantryItemId()).isEqualTo(pantry.getId()); // nothing lexical links the words: the id did
        assertThat(line.getNeedsReview()).isFalse();
        assertThat(line.getAmount()).isEqualByComparingTo("70");
        assertThat(line.getSaidName()).isEqualTo("zabkása");
    }

    @Test
    void hybrid_inventedId_fallsBackToMatcher() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity pantry = pantryItemPopulator.createFood(owner, "Zabpehely", LocalDate.now().plusDays(30));

        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"name":"zabpehely","searchTerms":[],"amount":60,"unit":"g","amountSource":"stated","code":null,
               "pantryItemId":"%s","recipeId":"not-a-uuid","kcal":220,"proteinG":8,"carbsG":38,"fatG":4}
            ]}""".formatted(UUID.randomUUID());
        MealAiDraftResponse res = service.draft(owner, LocalDate.now(), "[fake-meal:" + json + "]", null);

        assertThat(res.getItems().getFirst().getPantryItemId()).isEqualTo(pantry.getId()); // the matcher, by name
    }

    @Test
    void hybrid_code_mapsToShelfItem() {
        UUID owner = databasePopulator.populateUser(OWNER_EMAIL);
        PantryItemEntity usual = pantryItemPopulator.createFood(owner, "Teljes kiőrlésű pehely", LocalDate.now().plusDays(30));
        mealPopulator.createPantryMeal(owner, usual, LocalDate.now().minusDays(1)); // on his list as code 1

        String json = """
            {"slot":"breakfast","title":null,"note":null,"items":[
              {"name":"zabkása","searchTerms":[],"amount":50,"unit":"g","amountSource":"stated","code":1,
               "pantryItemId":null,"recipeId":null,"kcal":190,"proteinG":7,"carbsG":32,"fatG":3}
            ]}""";
        MealAiDraftResponse res = service.draft(owner, LocalDate.now(), "[fake-meal:" + json + "]", null);

        assertThat(res.getItems().getFirst().getPantryItemId()).isEqualTo(usual.getId());
    }
}
