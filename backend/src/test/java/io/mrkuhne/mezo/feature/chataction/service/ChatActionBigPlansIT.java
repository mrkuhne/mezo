package io.mrkuhne.mezo.feature.chataction.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.RecipeResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.service.HabitCatalogService;
import io.mrkuhne.mezo.feature.nutrition.service.NovaRule;
import io.mrkuhne.mezo.feature.nutrition.service.Sensitivity;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityLevel;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityProfile;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.recipe.service.RecipeService;
import io.mrkuhne.mezo.feature.season.SeasonFixture;
import io.mrkuhne.mezo.feature.season.entity.SeasonDraftJson;
import io.mrkuhne.mezo.feature.season.repository.SeasonMenuWeekRepository;
import io.mrkuhne.mezo.feature.season.repository.SeasonRepository;
import io.mrkuhne.mezo.feature.season.service.ExperimentService;
import io.mrkuhne.mezo.feature.season.service.SeasonService;
import io.mrkuhne.mezo.feature.season.service.ShoppingListService;
import io.mrkuhne.mezo.feature.train.service.MesoTemplateService;
import io.mrkuhne.mezo.support.fixture.AbBlock;
import io.mrkuhne.mezo.support.populator.HabitPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.RecipePopulator;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;

/** The plan cards (mezo-r36n9.414): drafted without a write, corrected in words, written by one tap, taken back. */
@Import(SeasonFixture.class)
class ChatActionBigPlansIT extends AbstractChatActionIT {

    @Autowired private SeasonFixture fixture;
    @Autowired private SeasonService seasons;
    @Autowired private MesoTemplateService templates;
    @Autowired private SeasonRepository seasonRows;
    @Autowired private SeasonMenuWeekRepository weeks;
    @Autowired private ShoppingListService shopping;
    @Autowired private ExperimentService experiments;
    @Autowired private HabitCatalogService habits;
    @Autowired private HabitPopulator habitDays;
    @Autowired private RecipeService recipes;
    @Autowired private RecipePopulator recipeRows;
    @Autowired private PantryItemPopulator foods;
    @Autowired private PantryItemRepository shelf;
    @Autowired private SensitivityService sensitivities;

    private UUID user;
    private AiConversationEntity talk;

    @BeforeEach
    void setUp() {
        user = fixture.owner("terv-" + UUID.randomUUID() + "@test.local");
        talk = conversations.conversation(user);
    }

    private List<ChatAction> say(String tool, String args) {
        return turn(user, talk, "Kérlek.", tool + " " + args).getActions();
    }

    private ChatAction card(String tool, String args) {
        List<ChatAction> cards = say(tool, args);
        assertThat(cards).as("%s %s", tool, args).hasSize(1);
        return cards.getFirst();
    }

    private ChatAction tap(ChatAction card) {
        ChatAction done = actions.confirm(user, card.getId(), null);
        assertThat(done.getStatus()).as("reason: %s", done.getReason()).isEqualTo("done");
        return done;
    }

    private void rutin() {
        seasons.activate(user, seasons.create(user, SeasonFixture.draft()).getId());
    }

    // --- habit ---

    private List<HabitDefEntity> mine() {
        return habits.activeOrderedWithoutBootstrap(user).stream().filter(d -> d.getHabitKey().startsWith("custom_")).toList();
    }

    @Test
    void testHabit_shouldBeCorrectedInWordsAndMarkTheChange_whenOnlyTheChangeIsSaid() {
        habits.ensureCatalog(user);
        habitsRoom();
        ChatAction first = card("propose_habit", "{\"title\":\"Nyújtás, 5 perc\",\"anchorCopy\":\"Reggeli kávé után\","
            + "\"why\":\"Kevésbé húzódik a hátad\",\"chainKey\":\"MORNING\"}");
        assertThat(first.getPayload()).doesNotContainKey("changed").containsEntry("chainKey", "MORNING");
        assertThat(first.getExpiresAt().toInstant()).isAfter(today.now().plus(Duration.ofDays(6)));
        assertThat(mine()).isEmpty();

        ChatAction second = card("propose_habit",
            "{\"anchorCopy\":\"Esti fogmosás után\",\"chainKey\":\"EVENING\",\"correction\":true}");
        assertThat(second.getPayload()).containsEntry("title", "Nyújtás, 5 perc").containsEntry("why", "Kevésbé húzódik a hátad")
            .containsEntry("chainKey", "EVENING").containsEntry("changed", List.of("anchorCopy", "chainKey"));
        assertThat(actions.confirm(user, first.getId(), null).getStatus()).isEqualTo("superseded");

        tap(second);
        assertThat(mine()).singleElement().satisfies(d -> assertThat(d.getTitle()).isEqualTo("Nyújtás, 5 perc"));
        actions.undo(user, second.getId());
        assertThat(mine()).isEmpty();
    }

    /** The seeded chains start full; a test needs room in them. */
    private void habitsRoom() {
        habits.activeOrderedWithoutBootstrap(user).forEach(d -> admin.deleteDef(user, d.getId()));
    }

    @Autowired private io.mrkuhne.mezo.feature.habit.service.HabitAdminService admin;

    @Test
    void testHabit_shouldStay_whenItWasTickedSince() {
        habits.ensureCatalog(user);
        habitsRoom();
        ChatAction card = card("propose_habit", "{\"title\":\"Séta ebéd után\",\"chainKey\":\"EVENING\"}");
        tap(card);
        habitDays.row(user, today.today(), mine().getFirst().getHabitKey(), "done");
        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.CHANGED);
        assertThat(mine()).hasSize(1);
    }

    @Test
    void testHabit_shouldGiveNoCard_whenTheChainIsFull() {
        habits.ensureCatalog(user);
        habitsRoom();
        for (int i = 0; i < 5; i++) {
            tap(card("propose_habit", "{\"title\":\"Szokás " + i + "\",\"chainKey\":\"MORNING\"}"));
        }
        assertThat(say("propose_habit", "{\"title\":\"Hatodik\",\"chainKey\":\"MORNING\"}")).isEmpty();
        assertThat(say("propose_habit", "{\"title\":\"szokás 1\",\"chainKey\":\"EVENING\"}")).isEmpty();
    }

    // --- experiment ---

    @Test
    void testExperiment_shouldNeedARutinThenStartAndStop_whenTapped() {
        String args = "{\"title\":\"Nincs kávé 14 óra után\"}";
        assertThat(say("propose_experiment", args)).isEmpty();
        rutin();
        ChatAction card = card("propose_experiment", args);
        assertThat(card.getPayload()).containsEntry("lengthDays", 14);
        assertThat(experiments.startable(user, today.today())).isEqualTo(ExperimentService.Startable.YES);

        ChatAction longer = card("propose_experiment", "{\"lengthDays\":21,\"correction\":true}");
        assertThat(longer.getPayload()).containsEntry("title", "Nincs kávé 14 óra után")
            .containsEntry("changed", List.of("lengthDays"));
        tap(longer);
        assertThat(experiments.startable(user, today.today())).isEqualTo(ExperimentService.Startable.ONE_RUNNING);
        assertThat(say("propose_experiment", "{\"title\":\"Másik\"}")).isEmpty();
        actions.undo(user, longer.getId());
        assertThat(experiments.startable(user, today.today())).isEqualTo(ExperimentService.Startable.YES);
    }

    @Test
    void testExperiment_shouldKeepRunning_whenADayWasMarkedSince() {
        rutin();
        ChatAction card = card("propose_experiment", "{\"title\":\"Korábbi vacsora\"}");
        tap(card);
        UUID id = experiments.list(user, today.today()).running().experiment().getId();
        experiments.markDay(user, id, today.today(), true, today.today());
        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.CHANGED);
    }

    // --- recipe ---

    private static String wish(String lines) {
        String json = "{\"reply\":\"Kész.\",\"draft\":{\"name\":\"Citromos csirke\",\"category\":\"dinner\",\"servings\":2,"
            + "\"steps\":[\"Süsd meg.\"],\"lines\":[" + lines + "]}}";
        return "{\"wish\":\"gyors vacsora [fake-workshop:" + json.replace("\"", "\\\"") + "]\"";
    }

    private static String estimate(String name, int amount, String unit) {
        return "{\"pantryItemId\":null,\"name\":\"" + name + "\",\"amount\":" + amount + ",\"unit\":\"" + unit
            + "\",\"kcal\":100,\"proteinG\":5,\"carbsG\":10,\"fatG\":2}";
    }

    private static String owned(UUID id, int amount) {
        return "{\"pantryItemId\":\"" + id + "\",\"name\":\"x\",\"amount\":" + amount
            + ",\"unit\":\"g\",\"kcal\":null,\"proteinG\":null,\"carbsG\":null,\"fatG\":null}";
    }

    @Test
    @SuppressWarnings("unchecked")
    void testRecipe_shouldWriteOnlyAtTheTap_whenDraftedCorrectedEditedAndUndone() {
        PantryItemEntity chicken = foods.createPricedFood(user, "Csirkemell", "meat", null, null, (short) 1);
        ChatAction first = card("propose_recipe", wish(owned(chicken.getId(), 300) + "," + estimate("Kuszkusz", 120, "g")) + "}");
        assertThat(recipes.list(user).getRecipes()).isEmpty();
        assertThat(shelf.findByCreatedByAndDeletedFalseOrderByNameAsc(user)).hasSize(1);
        assertThat(new ActionPayload(first.getPayload()).list("items")).extracting(i -> i.get("name"))
            .containsExactly("Csirkemell", "Kuszkusz");

        ChatAction card = card("propose_recipe", wish(owned(chicken.getId(), 350) + "," + estimate("Kuszkusz", 120, "g")
            + "," + estimate("Cukkini", 200, "g")) + ",\"correction\":true}");
        assertThat((List<String>) card.getPayload().get("changed")).containsExactly("item:Csirkemell", "item:Cukkini");

        Map<String, Object> edited = new LinkedHashMap<>(card.getPayload());
        edited.put("servings", 3);
        ChatAction done = actions.confirm(user, card.getId(), edited);
        assertThat(done.getStatus()).as("reason: %s", done.getReason()).isEqualTo("done");
        RecipeResponse saved = recipes.list(user).getRecipes().getFirst();
        assertThat(saved.getServings()).isEqualTo(3);
        assertThat(saved.getIngredients()).hasSize(3);
        assertThat(saved.getSteps()).containsExactly("Süsd meg.");
        assertThat(actions.confirm(user, card.getId(), null).getStatus()).isEqualTo("done");
        assertThat(recipes.list(user).getRecipes()).hasSize(1);

        actions.undo(user, card.getId());
        assertThat(recipes.list(user).getRecipes()).isEmpty();
        assertThat(shelf.findByCreatedByAndDeletedFalseOrderByNameAsc(user)).hasSize(3);
    }

    @Test
    void testRecipe_shouldNotTurnPiecesIntoGrams_whenAFoodOfThatNameIsMeasuredInGrams() {
        foods.createPricedFood(user, "Tojás", "eggs", null, null, (short) 1);
        ChatAction card = card("propose_recipe", wish(estimate("Tojás", 2, "db")) + "}");
        tap(card);
        assertThat(recipes.list(user).getRecipes().getFirst().getIngredients()).singleElement().satisfies(i -> {
            assertThat(i.getUnit()).isEqualTo("db");
            assertThat(i.getName()).isEqualTo("Tojás (db)");
        });
    }

    @Test
    void testRecipe_shouldGiveNoCard_whenItHasAnExcludedFood() {
        sensitivities.save(user, new SensitivityProfile(
            List.of(new Sensitivity("koriander", SensitivityLevel.AVOID, null)), NovaRule.defaults()));
        assertThat(say("propose_recipe", wish(estimate("Friss koriander", 10, "g")) + "}")).isEmpty();
    }

    @Test
    void testRecipe_shouldSayWhatItDoesNotKnow_whenHeHasAnAllergy() {
        sensitivities.save(user, new SensitivityProfile(
            List.of(new Sensitivity("peanuts", SensitivityLevel.ALLERGY, null)), NovaRule.defaults()));
        assertThat(card("propose_recipe", wish(estimate("Kuszkusz", 100, "g")) + "}").getPayload().get("note").toString())
            .contains("Kuszkusz");
    }

    @Test
    void testRecipe_shouldLeaveHisShelfRowAlone_whenTheEstimateHasItsName() {
        foods.createPricedFood(user, "Tojás", "eggs", 900, "db", (short) 1);
        tap(card("propose_recipe", wish(estimate("Tojás", 2, "db")) + "}"));
        assertThat(shelf.findByCreatedByAndDeletedFalseOrderByNameAsc(user))
            .filteredOn(i -> "Tojás".equals(i.getCatalog().getName())).singleElement()
            .satisfies(i -> assertThat(i.getPriceHuf()).isEqualTo(900));
    }

    @Test
    void testRecipe_shouldReadTheAllergenFromTheName_whenAnEstimateHasNoData() {
        sensitivities.save(user, new SensitivityProfile(
            List.of(new Sensitivity("milk", SensitivityLevel.INTOLERANCE, null)), NovaRule.defaults()));
        assertThat(say("propose_recipe", wish(estimate("Tejszín", 100, "ml")) + "}")).isEmpty();
        assertThat(say("propose_recipe", wish(estimate("Kókusztej", 100, "ml")) + "}")).hasSize(1);
        assertThat(say("propose_recipe", wish(estimate("Laktózmentes tejszín", 100, "ml")) + "}")).hasSize(1);
    }

    // --- menu ---

    private void library() {
        UUID meat = foods.createPricedFood(user, "Csirkemell", "meat", null, null, (short) 1).getId();
        UUID oats = foods.createPricedFood(user, "Zabpehely", "grains", null, null, (short) 1).getId();
        String[][] all = {{"Zabkása", "breakfast", "o"}, {"Rántotta", "breakfast", "o"}, {"Csirkés rizstál", "lunch", "m"},
            {"Lencsefőzelék", "lunch", "o"}, {"Túró, alma", "snack", "o"}, {"Lazac", "dinner", "m"}, {"Gulyás", "dinner", "m"},
            {"Zöldségleves", "dinner", "o"}, {"Görög saláta", "dinner", "o"}};
        List<UUID> ids = new java.util.ArrayList<>();
        for (String[] r : all) {
            ids.add(recipeRows.createRecipe(user, "m".equals(r[2]) ? meat : oats, r[0], r[1], List.of(), false).getId());
        }
        seasons.putRecipes(user, seasonRows.findActive(user).orElseThrow().getId(), ids, new HashSet<>(ids));
    }

    private static List<Map<String, Object>> meals(ChatAction card) {
        return new ActionPayload(card.getPayload()).list("days").stream()
            .flatMap(d -> new ActionPayload(d).list("meals").stream()).toList();
    }

    @Test
    void testMenu_shouldSaveTheShownWeekWithItsList_whenTappedAndTakeBothBack() {
        LocalDate monday = today.today().with(TemporalAdjusters.next(DayOfWeek.MONDAY));
        assertThat(say("propose_menu", "{}")).isEmpty(); // no Rutin
        rutin();
        assertThat(say("propose_menu", "{}")).isEmpty(); // no recipes
        library();
        ChatAction first = card("propose_menu", "{}");
        assertThat(weeks.findByCreatedByAndWeekStart(user, monday)).isEmpty();
        assertThat(new ActionPayload(first.getPayload()).list("days")).hasSize(7);

        ChatAction lean = card("propose_menu", "{\"avoid\":\"meat\",\"avoidWeekdays\":[2,5],\"correction\":true}");
        List<Map<String, Object>> days = new ActionPayload(lean.getPayload()).list("days");
        for (int d : new int[] {1, 4}) {
            assertThat(new ActionPayload(days.get(d)).list("meals")).extracting(m -> m.get("name"))
                .doesNotContain("Csirkés rizstál", "Lazac", "Gulyás");
        }
        for (int i = 0; i < 7; i++) {
            if (i != 1 && i != 4) {
                assertThat(new ActionPayload(days.get(i)).list("meals")).noneMatch(m -> m.containsKey("changed"));
            }
        }

        ChatAction card = card("propose_menu", "{\"swapDate\":\"" + monday + "\",\"swapSlot\":\"dinner\","
            + "\"swapRecipe\":\"görög\",\"correction\":true}");
        assertThat(new ActionPayload(new ActionPayload(card.getPayload()).list("days").getFirst()).list("meals"))
            .filteredOn(m -> "dinner".equals(m.get("slot"))).extracting(m -> m.get("name")).containsExactly("Görög saláta");

        tap(card);
        assertThat(weeks.findByCreatedByAndWeekStart(user, monday)).get().matches(w -> w.approved());
        var list = shopping.get(user, monday);
        assertThat(shopping.lists(user).getFirst().getItemCount()).isEqualTo(card.getPayload().get("shoppingCount"));
        assertThat(say("propose_menu", "{}")).isEmpty(); // already approved

        actions.undo(user, card.getId());
        assertThat(weeks.findByCreatedByAndWeekStart(user, monday)).isEmpty();
        assertThat(shopping.lists(user)).isEmpty();
        assertThat(list).isNotNull();
        assertThat(card("propose_menu", "{}")).isNotNull();
    }

    @Test
    void testTick_shouldTickALineOfTheListAndTakeItBack_whenHeBoughtIt() {
        rutin();
        library();
        LocalDate monday = today.today().with(TemporalAdjusters.next(DayOfWeek.MONDAY));
        tap(card("propose_menu", "{}"));
        var line = shopping.get(user, monday).getItems().getFirst();
        ChatAction card = card("propose_tick", "{\"names\":[\"" + line.getName() + "\"]}");
        assertThat(new ActionPayload(card.getPayload()).list("rows")).singleElement()
            .satisfies(r -> assertThat(String.valueOf(r.get("sub"))).endsWith("Jövő heti lista"));
        tap(card);
        assertThat(shopping.get(user, monday).getItems().getFirst().getChecked()).isTrue();
        actions.undo(user, card.getId());
        assertThat(shopping.get(user, monday).getItems().getFirst().getChecked()).isFalse();
    }

    @Test
    void testMenu_shouldStay_whenTheListWasTickedSince() {
        rutin();
        library();
        LocalDate monday = today.today().with(TemporalAdjusters.next(DayOfWeek.MONDAY));
        ChatAction card = card("propose_menu", "{}");
        tap(card);
        UUID item = shopping.get(user, monday).getItems().getFirst().getId();
        shopping.check(user, item, true);
        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.CHANGED);
    }

    @Test
    void testMenu_shouldExpire_whenAShownRecipeWasTakenOutSince() {
        rutin();
        library();
        ChatAction card = card("propose_menu", "{}");
        UUID used = UUID.fromString(meals(card).stream().map(m -> m.get("recipeId")).filter(java.util.Objects::nonNull)
            .findFirst().orElseThrow().toString());
        recipes.delete(user, used);
        ChatAction late = actions.confirm(user, card.getId(), null);
        assertThat(late.getStatus()).isEqualTo("expired");
        assertThat(late.getReason()).isNotBlank();
        assertThat(shopping.lists(user)).isEmpty();
    }

    @Test
    void testMenu_shouldPickAnotherMeal_whenHeNamesNoRecipe() {
        rutin();
        library();
        LocalDate tuesday = today.today().with(TemporalAdjusters.next(DayOfWeek.MONDAY)).plusDays(1);
        Object before = dinner(card("propose_menu", "{}"), tuesday);
        ChatAction other = card("propose_menu",
            "{\"swapDate\":\"" + tuesday + "\",\"swapSlot\":\"dinner\",\"correction\":true}");
        assertThat(dinner(other, tuesday)).isNotEqualTo(before);
        assertThat(meals(other)).filteredOn(m -> m.containsKey("changed")).hasSize(1);
    }

    private static Object dinner(ChatAction card, LocalDate date) {
        return new ActionPayload(card.getPayload()).list("days").stream().filter(d -> date.toString().equals(d.get("date")))
            .flatMap(d -> new ActionPayload(d).list("meals").stream()).filter(m -> "dinner".equals(m.get("slot")))
            .map(m -> m.get("name")).findFirst().orElseThrow();
    }

    @Test
    void testMenu_shouldKeepWhatHeLeftOut_whenHeAsksForAnotherWeek() {
        rutin();
        library();
        assertThat(meals(card("propose_menu", "{\"avoid\":\"lazac\"}"))).noneMatch(m -> "Lazac".equals(m.get("name")));
        for (int i = 0; i < 3; i++) {
            assertThat(meals(card("propose_menu", "{\"another\":true,\"correction\":true}")))
                .noneMatch(m -> "Lazac".equals(m.get("name")));
        }
    }

    @Autowired private io.mrkuhne.mezo.feature.season.service.MenuService menus;

    @Test
    void testMenu_shouldGiveBackHisEditedProposal_whenUndone() {
        rutin();
        library();
        LocalDate monday = today.today().with(TemporalAdjusters.next(DayOfWeek.MONDAY));
        var meal = menus.generate(user, monday).getDays().getFirst().getMeals().getLast();
        menus.swap(user, meal.getId(), menus.alternatives(user, meal.getId()).getFirst().getRecipeId());
        String his = menus.get(user, monday).getDays().toString();

        ChatAction card = card("propose_menu", "{\"another\":true}");
        tap(card);
        actions.undo(user, card.getId());
        assertThat(menus.get(user, monday).getDays().toString()).isEqualTo(his);
        assertThat(shopping.lists(user)).isEmpty();
    }

    @Test
    void testCorrection_shouldStartFresh_whenTheOldCardExpired() {
        ChatAction old = card("propose_rutin", "{\"goalKind\":\"cut\",\"targetWeightKg\":81.0,\"weeks\":6}");
        jdbc.update("update chat_action set expires_at = now() - interval '1 hour' where id = ?", old.getId());
        assertThat(card("propose_rutin", "{\"goalKind\":\"cut\",\"correction\":true}").getPayload())
            .containsEntry("weeks", 8).doesNotContainKey("changed");
    }

    @Autowired private org.springframework.jdbc.core.JdbcTemplate jdbc;

    // --- Rutin ---

    @Test
    void testRutin_shouldKeepItsOwnPace_whenOnlyTheLengthChanges() {
        seasons.activate(user, seasons.create(user, SeasonFixture.draft("cut", null, new java.math.BigDecimal("0.25"),
            SeasonFixture.GYM, SeasonFixture.SPORT)).getId());
        Map<?, ?> draft = (Map<?, ?>) card("propose_rutin", "{\"weeks\":8}").getPayload().get("draft");
        assertThat(draft.get("weeks")).isEqualTo(8);
        assertThat(((Number) draft.get("ratePctPerWeek")).doubleValue()).isEqualTo(0.25);
        assertThat(draft.get("targetWeightKg")).isNull();
    }

    @Test
    void testRutin_shouldDraftFromWhatTheAppKnowsAndWriteNothing() {
        ChatAction card = card("propose_rutin", "{\"goalKind\":\"cut\",\"targetWeightKg\":81.0,\"gymWeekdays\":[1,3,5],"
            + "\"guess\":\"Három edzésnap\"}");
        assertThat(card.getPayload()).containsEntry("startKg", 84.0).containsEntry("targetWeightKg", 81.0)
            .containsEntry("weeks", 8).containsEntry("gymDays", List.of(0, 2, 4)).doesNotContainKey("editing");
        assertThat((Integer) card.getPayload().get("kcal")).isBetween(1200, 4500);
        assertThat(card.getPayload().get("draft")).isInstanceOf(Map.class);

        ChatAction shorter = card("propose_rutin", "{\"weeks\":6,\"correction\":true}");
        assertThat(shorter.getPayload()).containsEntry("weeks", 6).containsEntry("targetWeightKg", 81.0)
            .containsEntry("gymDays", List.of(0, 2, 4));
        assertThat(seasonRows.findActive(user)).isEmpty();
    }

    @Test
    void testRutin_shouldCountTheTargetAgain_whenHeNeverNamedOne() {
        double eight = ((Number) card("propose_rutin", "{\"goalKind\":\"cut\"}").getPayload().get("targetWeightKg")).doubleValue();
        double four = ((Number) card("propose_rutin", "{\"weeks\":4,\"correction\":true}").getPayload().get("targetWeightKg"))
            .doubleValue();
        assertThat(84 - eight).isCloseTo(2 * (84 - four), org.assertj.core.api.Assertions.within(0.11));
    }

    @Test
    void testRutin_shouldOfferFullRoundsOnly_whenTheRunningBlockAlternatesTwoWeeks() {
        UUID template = templates.create(user, AbBlock.template(7)).getId();
        seasons.activate(user, seasons.create(user, SeasonFixture.draft()
            .withBlock(new SeasonDraftJson.Block("template", null, template))).getId());

        assertThat(say("propose_rutin", "{\"weeks\":8}")).isEmpty();
        assertThat(card("propose_rutin", "{\"weeks\":9}").getPayload()).containsEntry("weeks", 9);
    }

    @Test
    void testRutin_shouldGiveNoCard_whenTheLossWouldBeTooFast() {
        assertThat(say("propose_rutin", "{\"goalKind\":\"cut\",\"targetWeightKg\":74.0,\"weeks\":8}")).isEmpty();
        assertThat(say("propose_rutin", "{\"goalKind\":\"cut\",\"targetWeightKg\":90.0}")).isEmpty();
    }

    @Test
    void testRutin_shouldBeAChange_whenOneIsRunning() {
        rutin();
        ChatAction card = card("propose_rutin", "{\"gymWeekdays\":[2,4],\"gymTime\":\"07:00\"}");
        assertThat(card.getPayload()).containsEntry("editing", true).containsEntry("gymDays", List.of(1, 3))
            .containsEntry("seasonId", seasonRows.findActive(user).orElseThrow().getId().toString())
            .containsEntry("targetWeightKg", 80.0).containsEntry("weeks", 12).doesNotContainKey("changed");
        assertThat(card("propose_rutin", "{\"weeks\":8,\"targetWeightKg\":81.5,\"correction\":true}").getPayload())
            .containsEntry("targetWeightKg", 81.5).containsEntry("gymDays", List.of(1, 3));
    }
}
