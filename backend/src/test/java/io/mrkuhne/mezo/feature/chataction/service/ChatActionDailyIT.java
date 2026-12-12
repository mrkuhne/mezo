package io.mrkuhne.mezo.feature.chataction.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.CreateJournalEntryRequest;
import io.mrkuhne.mezo.api.dto.LogWeightRequest;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SetFuelSettingsRequest;
import io.mrkuhne.mezo.api.dto.SportSessionCreateRequest;
import io.mrkuhne.mezo.api.dto.SportSessionResponse;
import io.mrkuhne.mezo.api.dto.UpdateJournalEntryRequest;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightLogService;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.fuel.entity.ProtocolItemEntity;
import io.mrkuhne.mezo.feature.fuel.service.FuelSettingsService;
import io.mrkuhne.mezo.feature.fuel.service.IntakeService;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.service.HabitCatalogService;
import io.mrkuhne.mezo.feature.journal.service.JournalService;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService.Content;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import io.mrkuhne.mezo.feature.nutrition.service.DietSettingsService;
import io.mrkuhne.mezo.feature.nutrition.service.NovaRule;
import io.mrkuhne.mezo.feature.nutrition.service.Sensitivity;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityLevel;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityProfile;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.season.SeasonFixture;
import io.mrkuhne.mezo.feature.season.service.SeasonService;
import io.mrkuhne.mezo.feature.train.service.SportService;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.PantryCatalogPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.ProtocolPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;

/**
 * The everyday cards (mezo-r36n9.417): a draft writes nothing, a tap writes once, the undo brings back what was there,
 * and something he changed since is left alone.
 */
@Import(SeasonFixture.class)
class ChatActionDailyIT extends AbstractChatActionIT {

    @Autowired private SeasonFixture fixture;
    @Autowired private SeasonService seasons;
    @Autowired private HabitCatalogService habits;
    @Autowired private TickList ticks;
    @Autowired private io.mrkuhne.mezo.feature.habit.service.HabitService habitTicks;
    @jakarta.persistence.PersistenceContext private jakarta.persistence.EntityManager em;
    @Autowired private IntakeService intakes;
    @Autowired private PantryItemPopulator foods;
    @Autowired private PantryCatalogPopulator catalog;
    @Autowired private PantryItemRepository shelf;
    @Autowired private ProtocolPopulator protocols;
    @Autowired private SportService sports;
    @Autowired private MealPopulator mealRows;
    @Autowired private MealCorrectionService meals;
    @Autowired private WaterLogService water;
    @Autowired private WaterLogPopulator waterRows;
    @Autowired private WeightLogService weights;
    @Autowired private WeightLogRepository weightRows;
    @Autowired private JournalService journal;
    @Autowired private SensitivityService sensitivities;
    @Autowired private DietSettingsService diets;
    @Autowired private FuelSettingsService fuels;

    private UUID user;
    private AiConversationEntity talk;
    private LocalDate day;

    @BeforeEach
    void setUp() {
        user = fixture.owner("napi-" + UUID.randomUUID() + "@test.local");
        talk = conversations.conversation(user);
        day = today.today().minusDays(1); // an hour of „yesterday" is never in the future, whenever this runs
    }

    private MessageResponse say(String tool, String args) {
        return turn(user, talk, "Kérlek.", tool + " " + args);
    }

    private ChatAction card(String tool, String args) {
        List<ChatAction> cards = say(tool, args).getActions();
        assertThat(cards).as("%s %s", tool, args).hasSize(1);
        return cards.getFirst();
    }

    private void none(String tool, String args) {
        assertThat(say(tool, args).getActions()).as("%s %s", tool, args).isNullOrEmpty();
    }

    private ChatAction tap(ChatAction card) {
        ChatAction done = actions.confirm(user, card.getId(), null);
        assertThat(done.getStatus()).as("reason: %s", done.getReason()).isEqualTo("done");
        assertThat(actions.confirm(user, card.getId(), null).getExecutedAt()).isEqualTo(done.getExecutedAt());
        return done;
    }

    private void undo(ChatAction card) {
        assertThat(actions.undo(user, card.getId()).getStatus()).isEqualTo("undone");
    }

    private void keeps(ChatAction card) {
        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.CHANGED);
    }

    private static List<Map<String, Object>> rows(ChatAction card) {
        return new ActionPayload(card.getPayload()).list("rows");
    }

    private String at(String rest) {
        return "{\"date\":\"" + day + "\"" + (rest.isEmpty() ? "" : "," + rest) + "}";
    }

    // --- tick ---

    @Test
    void testTick_shouldTickHabitAndSupplementWithOneTap_whenBothAreNamed() {
        HabitDefEntity habit = habits.ensureCatalog(user).stream()
            .filter(d -> HabitDefEntity.MODE_MANUAL.equals(d.getMode())).findFirst().orElseThrow();
        PantryItemEntity omega = foods.createSupplement(user, "Omega-3");
        var protocol = protocols.createActiveProtocol(user);
        protocols.createProtocolItem(user, protocol.getId(), omega.getId(), "breakfast", null);
        day = today.today();

        ChatAction card = card("propose_tick", "{\"names\":[\"" + habit.getTitle() + "\",\"az omega 3-at\",\"sárkányfű\"]}"
            .replace("omega 3-at", "omega 3"));
        assertThat(rows(card)).extracting(r -> r.get("kind")).containsExactly("habit", "supplement");
        assertThat(card.getPayload()).containsEntry("missing", List.of("sárkányfű"));
        assertThat(ticks.doneAt(user, habit.getHabitKey(), day)).isEmpty();
        assertThat(intakes.listForDay(user, day).getIntakes()).isEmpty();

        tap(card);
        assertThat(ticks.doneAt(user, habit.getHabitKey(), day)).isPresent();
        assertThat(intakes.listForDay(user, day).getIntakes()).singleElement()
            .satisfies(i -> assertThat(i.getSlotKey()).isEqualTo("breakfast"));
        none("propose_tick", "{\"names\":[\"omega\"]}"); // already ticked

        undo(card);
        assertThat(ticks.doneAt(user, habit.getHabitKey(), day)).isEmpty();
        assertThat(intakes.listForDay(user, day).getIntakes()).isEmpty();
    }

    @Test
    void testTick_shouldLeaveASwitchedOffRowAlone_whenTapped() {
        foods.createSupplement(user, "Kreatin");
        foods.createSupplement(user, "Magnézium");
        ChatAction card = card("propose_tick", at("\"names\":[\"kreatint\",\"magnéziumot\"]"));
        rows(card).getFirst().put("off", true);
        Map<String, Object> edited = new java.util.LinkedHashMap<>(card.getPayload());
        List<Map<String, Object>> rows = rows(card);
        rows.getFirst().put("off", true);
        edited.put("rows", rows);
        assertThat(actions.confirm(user, card.getId(), edited).getStatus()).isEqualTo("done");
        assertThat(intakes.listForDay(user, day).getIntakes()).hasSize(1);
    }

    @Test
    void testTick_shouldAskInstead_whenTwoThingsFitOneName() {
        foods.createSupplement(user, "Magnézium citrát");
        foods.createSupplement(user, "Magnézium glicinát");
        none("propose_tick", at("\"names\":[\"magnézium\"]"));
        assertThat(rows(card("propose_tick", at("\"names\":[\"magnézium citrátot\"]")))).hasSize(1);
    }

    // --- sport ---

    private static SportSessionCreateRequest run(LocalDate date) {
        return SportSessionCreateRequest.builder().sport("running").date(date).time("18:00").duration(40)
            .rpe(new BigDecimal("6")).notes("parti kör").build();
    }

    @Test
    void testSport_shouldBeLoggedAndTakenBack_unlessEditedSince() {
        none("propose_sport", at("\"sport\":\"basketball\"")); // how long?
        ChatAction card = card("propose_sport", at("\"sport\":\"basketball\",\"durationMin\":90,\"rpe\":7,\"time\":\"18:30\""));
        assertThat(sports.onDay(user, day)).isEmpty();
        tap(card);
        SportSessionResponse saved = sports.onDay(user, day).getFirst();
        assertThat(saved.getKcal()).isEqualTo(card.getPayload().get("kcal"));
        assertThat(card("propose_sport", at("\"sport\":\"basketball\",\"durationMin\":30")).getPayload()).containsEntry("already", "18:30");

        sports.updateSportSession(user, saved.getId(), SportSessionCreateRequest.builder().duration(60).build());
        keeps(card);
        sports.updateSportSession(user, saved.getId(), SportSessionCreateRequest.builder().duration(90).rpe(new BigDecimal("7")).build());
        undo(card);
        assertThat(sports.onDay(user, day)).isEmpty();
    }

    @Test
    void testSportEvent_shouldJoinTheCalendarAndLeaveIt_whenUndone() {
        LocalDate ahead = today.today().plusDays(3);
        String args = "{\"sport\":\"volleyball\",\"date\":\"" + ahead + "\",\"time\":\"19:00\",\"kind\":\"match\"}";
        none("propose_sport_event", args.replace(ahead.toString(), day.toString()));
        ChatAction card = card("propose_sport_event", args);
        assertThat(sports.listEvents(user, ahead, ahead)).isEmpty();
        tap(card);
        assertThat(sports.listEvents(user, ahead, ahead)).singleElement().satisfies(e -> assertThat(e.getDurationMin()).isEqualTo(90));
        none("propose_sport_event", args);
        undo(card);
        assertThat(sports.listEvents(user, ahead, ahead)).isEmpty();
    }

    // --- fix and remove: the meal ---

    private MealEntity dinner(String first, String second) {
        Instant at = day.atTime(LocalTime.of(19, 20)).atZone(today.zone()).toInstant();
        return mealRows.createMealWithItems(user, day, "dinner", at, List.of(
            new MealPopulator.Line(first, "200", "30", "0", "5", (short) 1),
            new MealPopulator.Line(second, "150", "3", "30", "1", (short) 1)));
    }

    private Content meal(UUID id) {
        return meals.find(user, id).orElseThrow();
    }

    @Test
    void testRemoveMeal_shouldBringBackTheSameLines_whenUndone() {
        MealEntity meal = dinner("Próba csirke", "Próba rizs");
        Content before = meal(meal.getId());
        ChatAction card = card("propose_remove", at("\"target\":\"meal\",\"words\":\"csirkés vacsora\"".replace("csirkés", "csirke")));
        assertThat(meals.find(user, meal.getId())).isPresent();
        tap(card);
        assertThat(meals.find(user, meal.getId())).isEmpty();
        undo(card);
        assertThat(meal(meal.getId())).usingRecursiveComparison().withComparatorForType(BigDecimal::compareTo, BigDecimal.class)
            .isEqualTo(before);
    }

    @Test
    void testFixMeal_shouldChangeOneAmountOnly_andPutItBack() {
        MealEntity meal = dinner("Próba tojás", "Próba kenyér");
        Content before = meal(meal.getId());
        none("propose_fix", at("\"target\":\"meal\",\"item\":\"tojás\",\"amount\":120,\"unit\":\"g\"")); // kept in portions
        ChatAction card = card("propose_fix", at("\"target\":\"meal\",\"item\":\"tojás\",\"amount\":2,\"unit\":\"adag\""));
        assertThat(rows(card)).singleElement().satisfies(r -> assertThat(r).containsEntry("from", "1 adag").containsEntry("to", "2 adag"));
        assertThat(card.getPayload()).containsEntry("effect", "kb. 350 → 550 kcal");
        tap(card);
        assertThat(meal(meal.getId()).kcal()).isEqualTo(550);
        undo(card);
        assertThat(meal(meal.getId())).usingRecursiveComparison().withComparatorForType(BigDecimal::compareTo, BigDecimal.class)
            .isEqualTo(before);
    }

    @Test
    void testFixMeal_shouldTakeALineOffAndMoveIt_andPutBothBack() {
        MealEntity meal = dinner("Próba leves", "Próba zsemle");
        ChatAction card = card("propose_fix", at("\"target\":\"meal\",\"item\":\"zsemle\",\"amount\":0,\"slot\":\"lunch\",\"time\":\"13:00\""));
        tap(card);
        assertThat(meal(meal.getId())).satisfies(m -> {
            assertThat(m.slot()).isEqualTo("lunch");
            assertThat(m.lines()).singleElement().satisfies(l -> assertThat(l.name()).isEqualTo("Próba leves"));
        });
        undo(card);
        assertThat(meal(meal.getId())).satisfies(m -> {
            assertThat(m.slot()).isEqualTo("dinner");
            assertThat(m.lines()).hasSize(2);
        });
    }

    @Test
    void testFixMeal_shouldReplaceEverything_whenItWasToldAgain_andKeepALaterChange() {
        MealEntity meal = dinner("Próba pulyka", "Próba krumpli");
        String eggs = ChatActionPlanIT.EGGS;
        ChatAction card = card("propose_fix", at("\"target\":\"meal\",\"newText\":\"két tojás [fake-meal:" + eggs + "]\""));
        tap(card);
        assertThat(meal(meal.getId()).lines()).singleElement().satisfies(l -> assertThat(l.name()).isEqualTo("Tojás"));

        ChatAction second = card("propose_fix", at("\"target\":\"meal\",\"item\":\"tojás\",\"amount\":3"));
        tap(second);
        keeps(card);
        undo(second);
        undo(card);
        assertThat(meal(meal.getId()).lines()).extracting(MealCorrectionService.Line::name).containsExactly("Próba pulyka", "Próba krumpli");
    }

    @Test
    void testRemove_shouldAskInstead_whenTwoDinnersFit_andTakeTheLastWhenSaid() {
        dinner("Próba halászlé", "Próba kifli");
        MealEntity later = mealRows.createMealWithItems(user, day, "dinner", day.atTime(21, 5).atZone(today.zone()).toInstant(),
            List.of(new MealPopulator.Line("Próba túró", "200", "30", "0", "5", (short) 1)));
        none("propose_remove", at("\"target\":\"meal\",\"words\":\"vacsora\""));
        assertThat(card("propose_remove", at("\"target\":\"meal\",\"words\":\"vacsora\",\"last\":true")).getPayload())
            .containsEntry("id", later.getId().toString());
    }

    @Test
    void testRemove_shouldFindNothing_whenTheEntryIsSomeoneElses() {
        MealEntity meal = dinner("Próba saláta", "Próba olaj");
        ChatAction card = card("propose_remove", at("\"target\":\"meal\""));
        UUID other = fixture.owner("mas-" + UUID.randomUUID() + "@test.local");
        assertThat(turn(other, conversations.conversation(other), "Kérlek.", "propose_remove " + at("\"target\":\"meal\"")).getActions())
            .isNullOrEmpty();
        assertThatThrownBy(() -> actions.confirm(other, card.getId(), null)).hasMessage("RESOURCE_NOT_FOUND");
        assertThat(meals.find(user, meal.getId())).isPresent();
    }

    // --- fix and remove: the rest ---

    @Test
    void testRemoveWaterSportIntakeAndHabit_shouldRestoreEach_whenUndone() {
        waterRows.createWaterLog(user, day, 250);
        waterRows.createWaterLog(user, day, 500);
        ChatAction glass = card("propose_remove", at("\"target\":\"water\",\"words\":\"500\""));
        tap(glass);
        assertThat(water.sumForDay(user, day)).isEqualTo(250);
        undo(glass);
        assertThat(water.sumForDay(user, day)).isEqualTo(750);

        sports.logSportSession(user, run(day));
        SportSessionResponse session = sports.onDay(user, day).getFirst();
        ChatAction sport = card("propose_remove", at("\"target\":\"sport\",\"words\":\"futás\""));
        tap(sport);
        assertThat(sports.onDay(user, day)).isEmpty();
        undo(sport);
        assertThat(sports.onDay(user, day)).containsExactly(session);

        foods.createSupplement(user, "Cink");
        tap(card("propose_tick", at("\"names\":[\"cink\"]")));
        ChatAction taken = card("propose_remove", at("\"target\":\"supplement\",\"words\":\"cinket\""));
        tap(taken);
        assertThat(intakes.listForDay(user, day).getIntakes()).isEmpty();
        undo(taken);
        assertThat(intakes.listForDay(user, day).getIntakes()).hasSize(1);

        HabitDefEntity habit = habits.ensureCatalog(user).stream()
            .filter(d -> HabitDefEntity.MODE_MANUAL.equals(d.getMode())).findFirst().orElseThrow();
        tap(card("propose_tick", at("\"names\":[\"" + habit.getTitle() + "\"]")));
        var ticked = ticks.doneAt(user, habit.getHabitKey(), day).map(t -> t.truncatedTo(java.time.temporal.ChronoUnit.MILLIS));
        ChatAction tick = card("propose_remove", at("\"target\":\"habit\""));
        tap(tick);
        assertThat(ticks.doneAt(user, habit.getHabitKey(), day)).isEmpty();
        undo(tick);
        assertThat(ticks.doneAt(user, habit.getHabitKey(), day)).isEqualTo(ticked);
    }

    @Test
    void testWeight_shouldBeCorrectedAndDeletedAndComeBack_whenUndone() {
        noWeight();
        UUID old = weights.log(user, LogWeightRequest.builder().date(day).weightKg(new BigDecimal("82.9")).note("reggel").build()).getId();
        ChatAction fix = card("propose_fix", at("\"target\":\"weight\",\"weightKg\":81.9"));
        assertThat(rows(fix).getFirst()).containsEntry("from", "82,9 kg").containsEntry("to", "81,9 kg");
        tap(fix);
        assertThat(onDay()).containsExactly("81.90");
        undo(fix);
        assertThat(onDay()).containsExactly("82.90");
        assertThat(weights.exists(user, old)).isTrue();

        ChatAction remove = card("propose_remove", at("\"target\":\"weight\""));
        tap(remove);
        assertThat(onDay()).isEmpty();
        undo(remove);
        assertThat(onDay()).containsExactly("82.90");
    }

    /** The owner fixture weighs in every day. */
    private void noWeight() {
        weightRows.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscCreatedAtAsc(user, day, day)
            .forEach(w -> weights.delete(user, w.getId()));
    }

    private List<String> onDay() {
        return weightRows.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscCreatedAtAsc(user, day, day).stream()
            .map(w -> w.getWeightKg().setScale(2).toPlainString()).toList();
    }

    @Test
    void testWeight_shouldGiveNoCard_whenItComesFromAppleHealth() {
        noWeight();
        tx.executeWithoutResult(s -> weightRows.upsertFromHealth(user, "hk-" + UUID.randomUUID(), day, new BigDecimal("80.0")));
        none("propose_remove", at("\"target\":\"weight\""));
        none("propose_fix", at("\"target\":\"weight\",\"weightKg\":79"));
    }

    @Autowired private org.springframework.transaction.support.TransactionTemplate tx;

    @Test
    void testJournalAndSport_shouldBeCorrectedAndPutBack_unlessRewrittenSince() {
        UUID entry = journal.create(user, new CreateJournalEntryRequest().text("Jó edzés volt.").occurredOn(day).source("boop")).getId();
        ChatAction fix = card("propose_fix", at("\"target\":\"journal\",\"text\":\"Nehéz edzés volt.\""));
        tap(fix);
        assertThat(journal.findText(user, entry)).contains("Nehéz edzés volt.");
        journal.update(user, entry, new UpdateJournalEntryRequest().text("Más."));
        keeps(fix);
        journal.update(user, entry, new UpdateJournalEntryRequest().text("Nehéz edzés volt."));
        undo(fix);
        assertThat(journal.findText(user, entry)).contains("Jó edzés volt.");
        ChatAction gone = card("propose_remove", at("\"target\":\"journal\""));
        tap(gone);
        assertThat(journal.findText(user, entry)).isEmpty();
        undo(gone);
        assertThat(journal.findText(user, entry)).contains("Jó edzés volt.");

        sports.logSportSession(user, run(day));
        SportSessionResponse before = sports.onDay(user, day).getFirst();
        none("propose_fix", at("\"target\":\"sport\",\"durationMin\":40")); // it is that already
        ChatAction longer = card("propose_fix", at("\"target\":\"sport\",\"durationMin\":55"));
        tap(longer);
        assertThat(sports.onDay(user, day).getFirst()).satisfies(s -> {
            assertThat(s.getDuration()).isEqualTo(55);
            assertThat(s.getNotes()).isEqualTo("parti kör");
        });
        undo(longer);
        assertThat(sports.onDay(user, day)).containsExactly(before);
    }

    @Test
    void testWeightFix_shouldNotOvertakeALaterWeighIn_andMayMoveToAnotherDay() {
        noWeight();
        weights.log(user, LogWeightRequest.builder().date(day).weightKg(new BigDecimal("82.4")).build());
        weights.log(user, LogWeightRequest.builder().date(day).weightKg(new BigDecimal("83")).build());
        ChatAction fix = card("propose_fix", at("\"target\":\"weight\",\"words\":\"82,4\",\"weightKg\":82"));
        tap(fix);
        assertThat(onDay()).containsExactly("82.00", "83.00"); // in the order they were logged
        undo(fix);
        assertThat(onDay()).containsExactly("82.40", "83.00");

        ChatAction move = card("propose_fix", at("\"target\":\"weight\",\"words\":\"83\",\"newDate\":\"" + day.minusDays(1) + "\""));
        tap(move);
        assertThat(onDay()).containsExactly("82.40");
        undo(move);
        assertThat(onDay()).containsExactly("82.40", "83.00");
    }

    @Test
    void testFix_shouldKeepALaterEdit_whenOnlyTheFoodOrTheDayChangedSince() {
        MealEntity meal = dinner("Próba kacsa", "Próba káposzta");
        ChatAction amount = card("propose_fix", at("\"target\":\"meal\",\"item\":\"kacsa\",\"amount\":2"));
        tap(amount);
        tx.executeWithoutResult(s -> em.createNativeQuery("update meal_item set snapshot_name = 'Próba liba' where meal_id = :id and snapshot_name = 'Próba kacsa'")
            .setParameter("id", meal.getId()).executeUpdate());
        keeps(amount);

        UUID entry = journal.create(user, new CreateJournalEntryRequest().text("Rövid nap.").occurredOn(day).source("boop")).getId();
        ChatAction text = card("propose_fix", at("\"target\":\"journal\",\"text\":\"Hosszú nap.\""));
        tap(text);
        journal.update(user, entry, new UpdateJournalEntryRequest().text("Hosszú nap.").occurredOn(day.minusDays(1)));
        keeps(text);
    }

    @Test
    void testHabitTick_shouldBeTakenBackAndPutBack_evenPastTheBackfillDays() {
        HabitDefEntity habit = habits.ensureCatalog(user).stream()
            .filter(d -> HabitDefEntity.MODE_MANUAL.equals(d.getMode())).findFirst().orElseThrow();
        LocalDate old = today.today().minusDays(2);
        Instant at = old.atTime(21, 30).atZone(today.zone()).toInstant();
        habitTicks.putBack(user, habit.getHabitKey(), old, at);
        assertThat(ticks.doneAt(user, habit.getHabitKey(), old)).contains(at);
        none("propose_remove", "{\"date\":\"" + old + "\",\"target\":\"habit\"}"); // the habits page would not let him either
        habitTicks.takeBack(user, habit.getHabitKey(), old);
        assertThat(ticks.doneAt(user, habit.getHabitKey(), old)).isEmpty();
    }

    // --- pantry ---

    @Test
    void testPantry_shouldPutAKnownFoodOnTheShelfAndTakeItOff_unlessUsed() {
        String name = "Próba skyr " + UUID.randomUUID().toString().substring(0, 6);
        catalog.createFoodDefinition(user, name, null);
        ChatAction card = card("propose_pantry", "{\"name\":\"" + name + "\"}");
        assertThat(card.getPayload()).containsEntry("source", "catalog");
        assertThat(mine(name)).isNull();
        tap(card);
        assertThat(mine(name)).isNotNull();
        none("propose_pantry", "{\"name\":\"" + name + "\"}");

        mealRows.createPantryMeal(user, mine(name), day);
        keeps(card);
        assertThat(mine(name)).isNotNull();
    }

    private PantryItemEntity mine(String name) {
        return shelf.findByCreatedByAndDeletedFalseOrderByNameAsc(user).stream()
            .filter(i -> i.getCatalog().getName().equals(name)).findFirst().orElse(null);
    }

    // --- supplement ---

    @Test
    void testSupplement_shouldBePlacedWithoutAnInventedDose_thenChangedAndRemoved() {
        String name = "Próba ashwagandha " + UUID.randomUUID().toString().substring(0, 6);
        none("propose_supplement", "{\"action\":\"add\",\"name\":\"" + name + "\"}"); // when?
        ChatAction add = card("propose_supplement", "{\"action\":\"add\",\"name\":\"" + name + "\",\"slotKey\":\"evening\"}");
        assertThat(add.getPayload()).doesNotContainKey("dose").containsEntry("slotTitle", "Este");
        assertThat(ticks.active(user)).isEmpty();
        tap(add);
        ProtocolItemEntity placed = ticks.active(user).getFirst();
        assertThat(placed.getDose()).isNull();

        ChatAction change = card("propose_supplement",
            "{\"action\":\"change\",\"name\":\"" + name + "\",\"dose\":\"2 kapszula\",\"slotKey\":\"bedtime\"}");
        assertThat(change.getPayload()).containsEntry("fromSlotTitle", "Este").containsEntry("dose", "2 kapszula");
        tap(change);
        keeps(add); // he (or a later card) changed it
        undo(change);
        assertThat(ticks.active(user).getFirst()).satisfies(i -> {
            assertThat(i.getSlotKey()).isEqualTo("evening");
            assertThat(i.getDose()).isNull();
        });

        ChatAction remove = card("propose_supplement", "{\"action\":\"remove\",\"name\":\"" + name + "\"}");
        tap(remove);
        assertThat(ticks.active(user)).isEmpty();
        undo(remove);
        assertThat(ticks.active(user)).singleElement().satisfies(i -> assertThat(i.getId()).isEqualTo(placed.getId()));
        undo(add);
        assertThat(ticks.active(user)).isEmpty();
        assertThat(mine(name)).isNull();
    }

    @Test
    void testSupplement_shouldStayAsHeLeftIt_whenHeFilledItInOrPutItBackHimself() {
        PantryItemEntity zinc = foods.createSupplement(user, "Próba cink");
        var protocol = protocols.createActiveProtocol(user);
        protocols.createProtocolItem(user, protocol.getId(), zinc.getId(), "breakfast", null);
        protocols.createProtocolItem(user, protocol.getId(), zinc.getId(), "dinner", null);
        ChatAction change = card("propose_supplement",
            "{\"action\":\"change\",\"name\":\"próba cink\",\"fromSlotKey\":\"dinner\",\"slotKey\":\"evening\"}");
        Map<String, Object> edited = new java.util.LinkedHashMap<>(change.getPayload());
        edited.put("slotKey", "breakfast");
        assertThatThrownBy(() -> actions.confirm(user, change.getId(), edited)).hasMessage("CHAT_ACTION_SUPPLEMENT_THERE");
        tap(change); // the card is still good

        ChatAction remove = card("propose_supplement", "{\"action\":\"remove\",\"name\":\"próba cink\",\"fromSlotKey\":\"breakfast\"}");
        tap(remove);
        protocols.createProtocolItem(user, protocol.getId(), zinc.getId(), "breakfast", null);
        keeps(remove);
    }

    // --- food settings ---

    @Test
    void testFoodSettings_shouldChangeOnlyWhatWasNamed_andPutItBack() {
        fuels.setSettings(user, new SetFuelSettingsRequest().mealsPerDay(4).caffeineCutoff("14:00"));
        var diet = diets.getSettings(user);
        ChatAction card = card("propose_food_settings", "{\"mealsPerDay\":3,\"style\":\"high_protein\"}");
        assertThat(rows(card)).extracting(r -> r.get("label")).containsExactly("Étrendi stílus", "Étkezések naponta");
        assertThat(fuels.getSettings(user).getMealsPerDay()).isEqualTo(4);
        tap(card);
        assertThat(fuels.getSettings(user)).satisfies(f -> {
            assertThat(f.getMealsPerDay()).isEqualTo(3);
            assertThat(f.getCaffeineCutoff()).isEqualTo("14:00");
        });
        assertThat(diets.getSettings(user).getSplitPreset().getValue()).isEqualTo("high_protein");
        assertThat(diets.getSettings(user).getWaterMl()).isEqualTo(diet.getWaterMl());
        fuels.setSettings(user, new SetFuelSettingsRequest().mealsPerDay(5).caffeineCutoff("14:00"));
        keeps(card);
        fuels.setSettings(user, new SetFuelSettingsRequest().mealsPerDay(3).caffeineCutoff("14:00"));
        undo(card);
        assertThat(fuels.getSettings(user).getMealsPerDay()).isEqualTo(4);
        assertThat(diets.getSettings(user)).isEqualTo(diet);
    }

    @Test
    void testSensitivity_shouldWarnAndKeepTheOthers_whenEased() {
        Sensitivity milk = new Sensitivity("milk", SensitivityLevel.INTOLERANCE, "laktóz");
        Sensitivity nuts = new Sensitivity("nuts", SensitivityLevel.ALLERGY, null);
        sensitivities.save(user, new SensitivityProfile(List.of(milk, nuts), NovaRule.defaults()));
        none("propose_food_settings", "{\"sensitivity\":\"milk\",\"level\":\"none\",\"mealsPerDay\":5}");
        ChatAction card = card("propose_food_settings", "{\"sensitivity\":\"tej\",\"level\":\"none\"}");
        assertThat(card.getPayload()).containsEntry("weakens", true).containsKeys("ask", "warning");
        tap(card);
        assertThat(sensitivities.profile(user).items()).containsExactly(nuts);
        undo(card);
        assertThat(sensitivities.profile(user).items()).containsExactly(milk, nuts);
        ChatAction soy = card("propose_food_settings", "{\"sensitivity\":\"soybeans\",\"level\":\"avoid\"}");
        sensitivities.save(user, new SensitivityProfile(List.of(milk, nuts, new Sensitivity("soybeans", SensitivityLevel.ALLERGY, null)), NovaRule.defaults()));
        assertThat(actions.confirm(user, soy.getId(), null).getStatus()).isEqualTo("expired"); // it would ease it, unasked
        assertThat(card("propose_food_settings", "{\"sensitivity\":\"fish\",\"level\":\"avoid\"}").getPayload())
            .doesNotContainKey("weakens");
    }
}
