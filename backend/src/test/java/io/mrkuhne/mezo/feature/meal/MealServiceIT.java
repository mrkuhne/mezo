package io.mrkuhne.mezo.feature.meal;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.MealBreakdown;
import io.mrkuhne.mezo.api.dto.MealItemRequest;
import io.mrkuhne.mezo.api.dto.MealProvenance;
import io.mrkuhne.mezo.api.dto.MealRequest;
import io.mrkuhne.mezo.api.dto.MealResponse;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealProvenanceJson;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.meal.service.MealService;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryCatalogRepository;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.RecipePopulator;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Transactional;

@Transactional
class MealServiceIT extends AbstractIntegrationTest {

    @Autowired private MealService service;
    @Autowired private MealRepository repository;
    @Autowired private PantryItemPopulator pantryPopulator;
    @Autowired private RecipePopulator recipePopulator;
    @Autowired private PantryItemRepository pantryItemRepository;
    @Autowired private PantryCatalogRepository pantryCatalogRepository;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private io.mrkuhne.mezo.feature.biometrics.checkin.config.OwnerZoneProperties ownerZone;
    @Autowired private io.mrkuhne.mezo.feature.meal.repository.MealItemRepository mealItemRepository;

    /** JPA-managed shared EntityManager — reads the provenance envelope back fresh from the DB. */
    @PersistenceContext private EntityManager entityManager;

    private UUID owner;
    private UUID other;

    @BeforeEach
    void setUpOwners() {
        owner = databasePopulator.populateUser("a@test.local");
        other = databasePopulator.populateUser("b@test.local");
    }

    // 110 kcal / 23 P / 0 C / 1.5 F per 100 g serving (cf. PantryItemPopulator.createFood).
    private PantryItemEntity food(UUID who, String name) {
        return pantryPopulator.createFood(who, name, LocalDate.of(2026, 5, 25));
    }

    // RecipePopulator: 2 servings, two lines snapshot-per 100 g (110/13/4/4.5), amounts 250 + 20.
    // Túró 250 g -> factor 2.5 -> 275/32.5/10/11.25 -> round 275/33/10/11
    // Méz   20 g -> factor 0.2 ->  22/2.6/0.8/0.9   -> round  22/3/1/1
    // whole rollup = 297 / 36 / 11 / 12 ; per serving (÷2, HALF_UP) = 149 / 18 / 6 / 6
    private RecipeEntity recipe(UUID who) {
        PantryItemEntity src = food(who, "Túró forrás");
        return recipePopulator.createRecipe(who, src.getId());
    }

    private MealItemRequest recipeItem(UUID recipeId, String adag) {
        MealItemRequest i = new MealItemRequest();
        i.setSource("recipe");
        i.setRecipeId(recipeId);
        i.setAmount(new BigDecimal(adag));
        i.setUnit("adag");
        return i;
    }

    private MealItemRequest pantryItem(UUID pantryItemId, String grams) {
        MealItemRequest i = new MealItemRequest();
        i.setSource("pantry");
        i.setPantryItemId(pantryItemId);
        i.setAmount(new BigDecimal(grams));
        i.setUnit("g");
        return i;
    }

    /** An estimate-arm item (both FKs null, verbatim per-basis snapshot) — the AI confirm path. */
    private MealItemRequest estimateItem() {
        MealItemRequest i = new MealItemRequest();
        i.setSource("estimate");
        i.setAmount(new BigDecimal("1"));
        i.setUnit("db");
        i.setName("Csirkés wrap");
        i.setPer(new BigDecimal("1"));
        i.setBasisUnit("db");
        i.setKcal(new BigDecimal("450"));
        i.setProteinG(new BigDecimal("28"));
        i.setCarbsG(new BigDecimal("40"));
        i.setFatG(new BigDecimal("18"));
        return i;
    }

    private MealProvenance provenance(String origin, String rawText, String confidence) {
        MealProvenance p = new MealProvenance();
        p.setOrigin(origin);
        p.setRawText(rawText);
        p.setConfidence(confidence == null ? null : new BigDecimal(confidence));
        return p;
    }

    private MealRequest req(String slot, MealItemRequest... items) {
        MealRequest r = new MealRequest();
        r.setSlot(slot);
        r.setLoggedAt(OffsetDateTime.of(2026, 6, 24, 13, 20, 0, 0, ZoneOffset.UTC));
        r.setTitle("Ebéd");
        r.setItems(List.of(items));
        return r;
    }

    @Test
    void testCreate_shouldSnapshotRecipeArm_whenSourceIsRecipe() {
        RecipeEntity r = recipe(owner);

        MealResponse meal = service.create(owner, req("lunch", recipeItem(r.getId(), "1")));

        assertThat(meal.getId()).isNotNull();
        assertThat(meal.getSlot()).isEqualTo("lunch");
        assertThat(meal.getMealDate()).isEqualTo(LocalDate.of(2026, 6, 24));
        assertThat(meal.getItems()).singleElement().satisfies(i -> {
            assertThat(i.getSource()).isEqualTo("recipe");
            assertThat(i.getRecipeId()).isEqualTo(r.getId());
            assertThat(i.getPantryItemId()).isNull();
            assertThat(i.getName()).isEqualTo("Túrós tál"); // recipe name snapshot
            assertThat(i.getLineOrder()).isEqualTo(0);
            assertThat(i.getNova()).isEqualTo(1); // snapshot nova (Integer on the DTO)
            // per serving = whole rollup (297/36/11/12) ÷ 2 servings -> 149/18/6/6 ; amount 1 adag -> identity
            assertThat(i.getContribution().getKcal()).isEqualByComparingTo(BigDecimal.valueOf(149));
            assertThat(i.getContribution().getP()).isEqualByComparingTo(BigDecimal.valueOf(18));
        });
        // meal rollup = the single item contribution
        assertThat(meal.getMacros().getKcal()).isEqualByComparingTo(BigDecimal.valueOf(149));
        // deterministic score at write (mezo-yta): scalar present + 8-dim envelope (mezo-7797)
        assertThat(meal.getScore().getValue()).isNotNull();
        assertThat(meal.getScore().getValue().doubleValue()).isBetween(0.0, 1.0);
        assertThat(meal.getScore().getBreakdown()).isNotNull();
        assertThat(meal.getScore().getBreakdown().getDimensions()).hasSize(8);
    }

    /**
     * The grams of salt the scorer actually saw, read out of the WHO dimension's "Só" row
     * ({@code "{salt} g / {allotment} g keret"}) — the same rows MealApiIT digs the context out of.
     */
    private static double saltGramsOf(MealBreakdown breakdown) {
        String value = breakdown.getDimensions().stream()
            .filter(d -> "who".equals(d.getId())).findFirst().orElseThrow()
            .getContext().stream()
            .filter(row -> "Só".equals(row.getLabel())).findFirst().orElseThrow()
            .getValue();
        return Double.parseDouble(value.substring(0, value.indexOf(" g")));
    }

    @Test
    void testCreate_shouldScoreFromFrozenFacts_whenThePantryRowDriftedAfterTheRecipeWasSaved() {
        PantryItemEntity source = pantryPopulator.createFoodWithNutrients(owner, "Túró");
        RecipeEntity r = recipePopulator.createRecipe(owner, source.getId());

        // the pantry row drifts AFTER the recipe froze its snapshot: 0.4 g -> 40 g salt per 100 g
        source.getCatalog().setSaltG(new BigDecimal("40"));
        pantryCatalogRepository.saveAndFlush(source.getCatalog());

        MealResponse meal = service.create(owner, req("lunch", recipeItem(r.getId(), "1")));

        // Frozen: only line[0] carries salt — 0.4 g/100 g × 250 g = 1.0 g whole, ÷ 2 servings = 0.5 g
        // per adag. A live read of the DRIFTED row would score 40 × 2.5 + 40 × 0.2 = 108 g whole -> 54 g.
        assertThat(saltGramsOf(meal.getScore().getBreakdown())).isEqualTo(0.5);
    }

    @Test
    void testCreate_shouldSingleRoundRecipeContribution_whenPerServingIsFractional() {
        RecipeEntity r = recipe(owner); // whole rollup 297 kcal / 2 servings -> 148.5 per serving (fractional)

        MealResponse meal = service.create(owner, req("lunch", recipeItem(r.getId(), "2")));

        // ONE rounding, at the contribution boundary: round(148.5 × 2) = 297 — NOT the old double-round
        // round(round(148.5) × 2) = 298. Converges the recipe arm with the FE single-round
        // (fuelHooks.buildLine / LogMealSheet) and the already-exact pantry arm. amount 1 never diverged;
        // amount != 1 over a fractional per-serving did.
        assertThat(meal.getItems()).singleElement().satisfies(i ->
            assertThat(i.getContribution().getKcal()).isEqualByComparingTo(BigDecimal.valueOf(297)));
        assertThat(meal.getMacros().getKcal()).isEqualByComparingTo(BigDecimal.valueOf(297));
    }

    @Test
    void testCreate_shouldSnapshotPantryArm_whenSourcePantry() {
        PantryItemEntity p = food(owner, "Csirkemell"); // 110/23/0/1.5 per 100 g

        MealResponse meal = service.create(owner, req("lunch", pantryItem(p.getId(), "200")));

        assertThat(meal.getItems()).singleElement().satisfies(i -> {
            assertThat(i.getSource()).isEqualTo("pantry");
            assertThat(i.getPantryItemId()).isEqualTo(p.getId());
            assertThat(i.getRecipeId()).isNull();
            assertThat(i.getName()).isEqualTo("Csirkemell");
            // factor = 200 / 100 = 2 -> 220/46/0/3
            assertThat(i.getContribution().getKcal()).isEqualByComparingTo(BigDecimal.valueOf(220));
            assertThat(i.getContribution().getP()).isEqualByComparingTo(BigDecimal.valueOf(46));
            assertThat(i.getContribution().getF()).isEqualByComparingTo(BigDecimal.valueOf(3));
        });
        assertThat(meal.getMacros().getKcal()).isEqualByComparingTo(BigDecimal.valueOf(220));
    }

    @Test
    void testCreate_shouldOrderItemsByRequestIndex_whenMixedArms() {
        RecipeEntity r = recipe(owner);
        PantryItemEntity p = food(owner, "Csirkemell");

        MealResponse meal = service.create(owner, req("lunch",
            pantryItem(p.getId(), "100"), recipeItem(r.getId(), "1")));

        assertThat(meal.getItems()).extracting("lineOrder").containsExactly(0, 1);
        assertThat(meal.getItems()).extracting("source").containsExactly("pantry", "recipe");
    }

    @Test
    void testCreate_shouldReject_whenRecipeMissingOrForeign() {
        RecipeEntity foreign = recipe(other);

        assertThatThrownBy(() -> service.create(owner, req("lunch", recipeItem(UUID.randomUUID(), "1"))))
            .isInstanceOf(io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> service.create(owner, req("lunch", recipeItem(foreign.getId(), "1"))))
            .isInstanceOf(io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException.class);
    }

    @Test
    void testCreate_shouldReject_whenPantryMissingOrForeign() {
        PantryItemEntity foreign = food(other, "Idegen");

        assertThatThrownBy(() -> service.create(owner, req("lunch", pantryItem(UUID.randomUUID(), "100"))))
            .isInstanceOf(io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> service.create(owner, req("lunch", pantryItem(foreign.getId(), "100"))))
            .isInstanceOf(io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException.class);
    }

    @Test
    void testCreate_shouldDefaultMealDateToNow_whenLoggedAtNull() {
        PantryItemEntity p = food(owner, "Csirkemell");
        MealRequest r = req("snack", pantryItem(p.getId(), "100"));
        r.setLoggedAt(null);

        // mealDate is the OWNER zone's day (mezo-wui0z), never the UTC one: capture the day AROUND the
        // call so the owner's midnight between the two reads cannot flip the assert.
        LocalDate dayBefore = LocalDate.now(ownerZone.zoneId());
        MealResponse meal = service.create(owner, r);
        LocalDate dayAfter = LocalDate.now(ownerZone.zoneId());

        assertThat(meal.getLoggedAt()).isNotNull();
        assertThat(meal.getMealDate()).isIn(dayBefore, dayAfter);
    }

    @Test
    void testUpdate_shouldFullReplaceItems_whenItemsAddedRemovedReordered() {
        PantryItemEntity a = food(owner, "Alpha");   // 110/23/0/1.5 per 100 g
        PantryItemEntity b = food(owner, "Bravo");
        MealResponse created = service.create(owner,
            req("lunch", pantryItem(a.getId(), "100"), pantryItem(b.getId(), "100")));

        // Replace with: b reordered first at 150 g, a removed, recipe added.
        RecipeEntity r = recipe(owner);
        MealRequest v2 = req("dinner", pantryItem(b.getId(), "150"), recipeItem(r.getId(), "1"));
        v2.setTitle("V2");
        service.update(owner, created.getId(), v2);

        MealResponse after = service.getDay(owner, LocalDate.of(2026, 6, 24)).getMeals().stream()
            .filter(m -> m.getId().equals(created.getId())).findFirst().orElseThrow();
        assertThat(after.getSlot()).isEqualTo("dinner");
        assertThat(after.getTitle()).isEqualTo("V2");
        assertThat(after.getItems()).extracting("source").containsExactly("pantry", "recipe");
        assertThat(after.getItems()).extracting("lineOrder").containsExactly(0, 1);
        // Bravo 150 g -> factor 1.5 -> 165 kcal ; recipe 1 adag -> 149 kcal -> rollup 314.
        assertThat(after.getMacros().getKcal()).isEqualByComparingTo(BigDecimal.valueOf(314));
    }

    /** Writes coach prose into the stored envelope, as {@code MealCoachStore.writeProse} would. */
    private void narrate(UUID mealId) {
        MealEntity meal = repository.findById(mealId).orElseThrow();
        MealBreakdownJson b = meal.getBreakdown();
        meal.setBreakdown(new MealBreakdownJson(b.value(), b.confidence(), "Rendben volt.", "Jó ebéd",
            b.dimensions(), List.of(), b.tools(), b.formulaVersion(), List.of()));
        repository.saveAndFlush(meal);
    }

    private MealBreakdownJson breakdownOf(UUID mealId) {
        return repository.findById(mealId).orElseThrow().getBreakdown();
    }

    @Test
    void testUpdate_shouldKeepTheCoachProse_whenOnlyTheTimeAndTitleChange() {
        PantryItemEntity a = food(owner, "Alpha");
        MealResponse created = service.create(owner, req("lunch", pantryItem(a.getId(), "100.0")));
        narrate(created.getId());

        MealRequest moved = req("lunch", pantryItem(a.getId(), "100"));
        moved.setLoggedAt(OffsetDateTime.of(2026, 6, 24, 14, 5, 0, 0, ZoneOffset.UTC));
        moved.setTitle("Késői ebéd");
        service.update(owner, created.getId(), moved);

        MealBreakdownJson after = breakdownOf(created.getId());
        assertThat(after.summary()).isEqualTo("Rendben volt.");
        assertThat(after.tagline()).isEqualTo("Jó ebéd");
        assertThat(after.value()).isNotNull();
    }

    @Test
    void testUpdate_shouldDropTheCoachProse_whenAnAmountChanges() {
        PantryItemEntity a = food(owner, "Alpha");
        MealResponse created = service.create(owner, req("lunch", pantryItem(a.getId(), "100")));
        narrate(created.getId());

        service.update(owner, created.getId(), req("lunch", pantryItem(a.getId(), "150")));

        assertThat(breakdownOf(created.getId()).summary()).isNull();
    }

    @Test
    void testUpdate_shouldDropTheCoachProse_whenTheSlotChanges() {
        PantryItemEntity a = food(owner, "Alpha");
        MealResponse created = service.create(owner, req("lunch", pantryItem(a.getId(), "100")));
        narrate(created.getId());

        service.update(owner, created.getId(), req("dinner", pantryItem(a.getId(), "100")));

        assertThat(breakdownOf(created.getId()).summary()).isNull();
    }

    @Test
    void testCreate_shouldPersistProvenance_whenAiConfirmed() {
        MealRequest create = req("lunch", estimateItem());
        MealProvenance envelope = provenance("ai-text", "csirkés wrap", "0.80");
        envelope.setModel("gemini-2.5-flash"); // model passthrough asserted since mezo-j4e6
        create.setProvenance(envelope);

        MealResponse created = service.create(owner, create);

        // Re-read the row fresh from the DB (not the managed instance) to prove the mapper wrote it.
        entityManager.flush();
        entityManager.clear();
        MealProvenanceJson persisted = repository.findById(created.getId()).orElseThrow().getProvenance();
        assertThat(persisted).isNotNull();
        assertThat(persisted.origin()).isEqualTo("ai-text");
        assertThat(persisted.rawText()).isEqualTo("csirkés wrap");
        assertThat(persisted.confidence()).isEqualByComparingTo(new BigDecimal("0.80"));
        assertThat(persisted.model()).isEqualTo("gemini-2.5-flash");
    }

    @Test
    void testUpdate_shouldReplaceThenClearProvenance_whenReConfirmedThenManual() {
        MealRequest create = req("lunch", estimateItem());
        create.setProvenance(provenance("ai-text", "csirkés wrap", "0.80"));
        MealResponse created = service.create(owner, create);

        // Re-confirm with a DIFFERENT envelope -> the update-path setProvenance replaces it.
        MealRequest reConfirm = req("lunch", estimateItem());
        reConfirm.setProvenance(provenance("ai-photo", "photo of a wrap", "0.55"));
        service.update(owner, created.getId(), reConfirm);

        entityManager.flush();
        entityManager.clear();
        MealProvenanceJson replaced = repository.findById(created.getId()).orElseThrow().getProvenance();
        assertThat(replaced.origin()).isEqualTo("ai-photo");
        assertThat(replaced.rawText()).isEqualTo("photo of a wrap");
        assertThat(replaced.confidence()).isEqualByComparingTo(new BigDecimal("0.55"));

        // Manual edit with no provenance -> the column is nulled (manual/legacy row).
        service.update(owner, created.getId(), req("lunch", estimateItem()));

        entityManager.flush();
        entityManager.clear();
        assertThat(repository.findById(created.getId()).orElseThrow().getProvenance()).isNull();
    }

    @Test
    void testUpdate_shouldReturn404_whenForeignMeal() {
        PantryItemEntity p = food(owner, "Csirkemell");
        MealResponse mine = service.create(owner, req("lunch", pantryItem(p.getId(), "100")));

        assertThatThrownBy(() -> service.update(other, mine.getId(),
            req("lunch", pantryItem(p.getId(), "100"))))
            .isInstanceOf(io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException.class);
    }

    @Test
    void testDelete_shouldReturn404_whenForeignMeal() {
        PantryItemEntity p = food(owner, "Csirkemell");
        MealResponse mine = service.create(owner, req("lunch", pantryItem(p.getId(), "100")));

        assertThatThrownBy(() -> service.delete(other, mine.getId()))
            .isInstanceOf(io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException.class);
    }

    @Test
    void testDelete_shouldHideMealAndSoftDeleteItems_whenOwned() {
        PantryItemEntity p = food(owner, "Csirkemell");
        MealResponse mine = service.create(owner,
            req("lunch", pantryItem(p.getId(), "100"), pantryItem(p.getId(), "50")));

        service.delete(owner, mine.getId());

        // Meal is hidden by the owner-scoped day finder...
        assertThat(service.getDay(owner, LocalDate.of(2026, 6, 24)).getMeals())
            .noneMatch(m -> m.getId().equals(mine.getId()));
        // ...and its items are soft-deleted too (no live meal_item rows remain).
        assertThat(mealItemRepository.softDeleteByMealId(mine.getId())).isZero();
    }
}
