package io.mrkuhne.mezo.feature.chataction.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.MealItemRequest;
import io.mrkuhne.mezo.api.dto.MealRequest;
import io.mrkuhne.mezo.feature.meal.service.MealService;
import io.mrkuhne.mezo.feature.meal.service.dayplan.DayPlanService;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.DayPlanWindow;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.WindowState;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import io.mrkuhne.mezo.feature.train.service.RecoveryReturnService;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;

/** Meal, workout, skip, recovery and screen cards: a tap writes through the app's own service, the undo takes it back. */
class ChatActionPlanIT extends AbstractChatActionIT {

    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final String[] DAY = {"Hét", "Kedd", "Sze", "Csü", "Pén", "Szo", "Vas"};
    static final String EGGS = "{\\\"slot\\\":\\\"breakfast\\\",\\\"title\\\":\\\"Reggeli\\\",\\\"note\\\":null,"
        + "\\\"items\\\":[{\\\"name\\\":\\\"Tojás\\\",\\\"amount\\\":2,\\\"unit\\\":\\\"db\\\",\\\"kcal\\\":156,"
        + "\\\"proteinG\\\":13,\\\"carbsG\\\":1,\\\"fatG\\\":11}]}";

    /** The real clock, except that a test may set the week it needs. */
    static final class SettableClock extends Clock {
        volatile Clock delegate = Clock.systemUTC();

        @Override public ZoneId getZone() { return delegate.getZone(); }
        @Override public Clock withZone(ZoneId zone) { return delegate.withZone(zone); }
        @Override public Instant instant() { return delegate.instant(); }
    }

    @TestConfiguration
    static class ClockConfig {
        @Bean
        SettableClock chatActionTestClock() {
            return new SettableClock();
        }
    }

    @Autowired private SettableClock clock;
    @Autowired private TrainPopulator train;
    @Autowired private EffectivePlanService plan;
    @Autowired private PlannedSkipService skips;
    @Autowired private RecoveryReturnService recovery;
    @Autowired private MealService meals;
    @Autowired private DayPlanService dayPlan;

    @Autowired private io.mrkuhne.mezo.support.populator.PantryCatalogPopulator catalog;
    @Autowired private io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository shelf;

    private UUID user;
    private WorkoutSessionEntity session;

    @BeforeEach
    void setUp() {
        user = users.populateUser("plan-" + UUID.randomUUID() + "@test.local");
    }

    @AfterEach
    void resetClock() {
        clock.delegate = Clock.systemUTC();
    }

    /** One gym day on {@code date}'s weekday. */
    private void gymOn(LocalDate date) {
        int dow = date.getDayOfWeek().getValue() - 1;
        session = train.createTemplateDay(user, train.createActiveMeso(user).getId(), DAY[dow]);
        train.createExercise(user, session.getId(), "Evezés", 0);
        train.createGymSlot(user, dow, "17:30");
    }

    /** Tuesday 07:00 of this week, so the rest of the week is always ahead. */
    private LocalDate onTuesday() {
        // mezo-r36n9.459: never in the future — on a Monday "this week's Tuesday" is tomorrow, and the recovery
        // service (real clock) refuses a start that has not come yet
        LocalDate tuesday = LocalDate.now(BUD).with(TemporalAdjusters.previousOrSame(DayOfWeek.TUESDAY));
        clock.delegate = Clock.fixed(tuesday.atTime(7, 0).atZone(BUD).toInstant(), BUD);
        return tuesday;
    }

    private ChatAction confirm(ChatAction card) {
        ChatAction done = actions.confirm(user, card.getId(), null);
        assertThat(done.getStatus()).as("reason: %s", done.getReason()).isEqualTo("done");
        return done;
    }

    private ChatAction eggs() {
        return propose(user, "propose_meal", "{\"text\":\"két tojás [fake-meal:" + EGGS + "]\"}");
    }

    @Test
    @SuppressWarnings("unchecked")
    void testMeal_shouldSaveTheEditedAmount_whenConfirmedWithAnEdit() {
        ChatAction card = eggs();
        assertThat(meals.getDay(user, today.today()).getMeals()).isEmpty();
        Map<String, Object> line = ((List<Map<String, Object>>) card.getPayload().get("items")).getFirst();
        assertThat(line).containsEntry("name", "Tojás").doesNotContainKey("alternatives");

        line.put("amount", 3);
        ChatAction done = actions.confirm(user, card.getId(), card.getPayload());
        assertThat(done.getStatus()).as("reason: %s", done.getReason()).isEqualTo("done");
        assertThat(meals.getDay(user, today.today()).getMeals()).singleElement()
            .satisfies(m -> assertThat(m.getItems().getFirst().getAmount()).isEqualByComparingTo("3"));
        actions.undo(user, card.getId());
        assertThat(meals.getDay(user, today.today()).getMeals()).isEmpty();
    }

    @Test
    void testMeal_shouldNotBeDeleted_whenItWasEditedSince() {
        ChatAction card = eggs();
        confirm(card);
        var saved = meals.getDay(user, today.today()).getMeals().getFirst();
        meals.update(user, saved.getId(), MealRequest.builder().slot("breakfast").title("Más").items(List.of(
            MealItemRequest.builder().source("estimate").name("Tojás").amount(new BigDecimal("1")).unit("db")
                .kcal(new BigDecimal("78")).proteinG(BigDecimal.ONE).carbsG(BigDecimal.ONE).fatG(BigDecimal.ONE)
                .per(BigDecimal.ONE).basisUnit("db").build())).build());

        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.CHANGED);
        assertThat(meals.getDay(user, today.today()).getMeals()).hasSize(1);
    }

    @Test
    void testMoveWorkout_shouldMoveAndComeBack_whenConfirmedAndUndone() {
        LocalDate tuesday = onTuesday();
        LocalDate thursday = tuesday.plusDays(2);
        LocalDate saturday = tuesday.plusDays(4);
        gymOn(thursday);
        ChatAction card = propose(user, "propose_move_workout", "{\"toDate\":\"" + saturday + "\",\"time\":\"10:00\"}");
        assertThat(card.getPayload()).containsEntry("fromDate", thursday.toString()).containsEntry("fromTime", "17:30");
        assertThat((List<?>) card.getPayload().get("targets")).hasSize(5);

        confirm(card);
        assertThat(plan.plannedSession(user, thursday)).isEmpty();
        assertThat(plan.plannedSession(user, saturday)).get()
            .satisfies(p -> assertThat(p.time(java.util.Optional.empty())).isEqualTo(LocalTime.of(10, 0)));
        actions.undo(user, card.getId());
        assertThat(plan.plannedSession(user, thursday)).isPresent();
        assertThat(plan.plannedSession(user, saturday)).isEmpty();
    }

    @Test
    void testMoveWorkout_shouldExpire_whenTheSessionWasDoneMeanwhile() {
        LocalDate tuesday = onTuesday();
        gymOn(tuesday.plusDays(2));
        ChatAction card = propose(user, "propose_move_workout", "{\"toDate\":\"" + tuesday.plusDays(4) + "\"}");
        train.createWorkoutInstance(user, session, tuesday.plusDays(2), "completed");

        ChatAction after = actions.confirm(user, card.getId(), null);
        assertThat(after.getStatus()).isEqualTo("expired");
        assertThat(plan.plannedSession(user, tuesday.plusDays(4))).isEmpty();
    }

    @Test
    void testWorkoutTime_shouldShiftTheStart_whenConfirmed() {
        LocalDate thursday = onTuesday().plusDays(2);
        gymOn(thursday);
        ChatAction card = propose(user, "propose_workout_time", "{\"time\":\"18:30\"}");
        assertThat(card.getPayload()).containsEntry("date", thursday.toString()).containsEntry("time", "18:30");
        confirm(card);
        assertThat(plan.plannedSession(user, thursday).orElseThrow().ledgerTime()).isEqualTo(LocalTime.of(18, 30));
        actions.undo(user, card.getId());
        assertThat(plan.plannedSession(user, thursday).orElseThrow().ledgerTime()).isNull();
    }

    @Test
    void testSkipWorkout_shouldExcuseTheDay_whenConfirmed() {
        LocalDate day = today.today();
        gymOn(day);
        ChatAction card = propose(user, "propose_skip_workout", "{\"reason\":\"TIRED\"}");
        assertThat(card.getPayload()).containsEntry("kind", "gym").containsEntry("time", "17:30");
        confirm(card);
        assertThat(skips.verdictsBetween(user, day, day)).hasSize(1);
        actions.undo(user, card.getId());
        assertThat(skips.verdictsBetween(user, day, day)).isEmpty();
    }

    @Test
    void testSkipMeal_shouldSkipTheWindow_whenConfirmed() {
        LocalDate day = today.today();
        DayPlanWindow open = dayPlan.plan(user, day).windows().getFirst();
        ChatAction card = propose(user, "propose_skip_meal", "{\"slot\":\"" + open.slot().wire() + "\"}");
        assertThat(card.getPayload()).containsEntry("ordinal", 1).containsEntry("label", open.label());
        confirm(card);
        assertThat(dayPlan.plan(user, day).windows().getFirst().state()).isEqualTo(WindowState.SKIPPED);
        actions.undo(user, card.getId());
        assertThat(dayPlan.plan(user, day).windows().getFirst().state()).isNotEqualTo(WindowState.SKIPPED);
    }

    @Test
    void testRecovery_shouldRestoreTheEarlierOne_whenAnEditIsUndone() {
        ChatAction first = propose(user, "propose_recovery", "{\"category\":\"ILLNESS\",\"estimate\":\"FEW_DAYS\"}");
        confirm(first);
        ChatAction edit = propose(user, "propose_recovery", "{\"category\":\"ILLNESS\",\"estimate\":\"WEEK\"}");
        assertThat(edit.getPayload()).containsEntry("editing", true);
        confirm(edit);
        assertThatThrownBy(() -> actions.undo(user, first.getId())).hasMessage(ChatActionErrors.CHANGED);

        actions.undo(user, edit.getId());
        assertThat(recovery.state(user).getPeriod().getEstimate().getValue()).isEqualTo("FEW_DAYS");
        actions.undo(user, first.getId());
        assertThat(recovery.state(user).getPeriod()).isNull();
    }

    @Test
    void testOpenScreen_shouldOnlyOfferKnownScreens() {
        assertThat(propose(user, "propose_open_screen", "{\"screen\":\"suly\"}").getPayload())
            .containsEntry("title", "Súly");
        assertThat(propose(user, "propose_open_screen", "{\"screen\":\"sajat_edzes\"}").getPayload())
            .containsEntry("title", "Egyedi edzés");
        assertThat(turn(user, conversations.conversation(user), "Kérlek.",
            "propose_open_screen {\"screen\":\"gyogyszer\"}").getActions()).isNullOrEmpty();
    }

    @Test
    void testMoveWorkout_shouldTakeTheShiftedStartAlong_whenTheSessionWasShiftedBefore() {
        LocalDate thursday = onTuesday().plusDays(2);
        gymOn(thursday);
        confirm(propose(user, "propose_workout_time", "{\"time\":\"19:00\"}"));
        ChatAction move = propose(user, "propose_move_workout", "{\"toDate\":\"" + thursday.plusDays(2) + "\"}");
        assertThat(move.getPayload()).containsEntry("time", "19:00");
        confirm(move);
        assertThat(plan.plannedSession(user, thursday.plusDays(2))).get()
            .satisfies(p -> assertThat(p.time(java.util.Optional.empty())).isEqualTo(LocalTime.of(19, 0)));
    }

    @Test
    void testRecovery_shouldStayEditable_whenItBeganMoreThanAWeekAgo() {
        ChatAction first = propose(user, "propose_recovery", "{\"category\":\"ILLNESS\",\"estimate\":\"FEW_DAYS\"}");
        confirm(first);
        LocalDate began = recovery.state(user).getPeriod().getStartDate();
        clock.delegate = Clock.offset(Clock.systemUTC(), java.time.Duration.ofDays(9));

        ChatAction edit = propose(user, "propose_recovery", "{\"category\":\"ILLNESS\",\"estimate\":\"WEEK\"}");
        confirm(edit);
        assertThat(recovery.state(user).getPeriod().getStartDate()).isEqualTo(began);
        actions.undo(user, edit.getId());
        assertThat(recovery.state(user).getPeriod().getEstimate().getValue()).isEqualTo("FEW_DAYS");
    }

    @Test
    void testMeal_shouldKeepItsUsualHour_whenToldLongAfter() {
        LocalDate tuesday = onTuesday();
        clock.delegate = Clock.fixed(tuesday.atTime(20, 0).atZone(BUD).toInstant(), BUD);
        assertThat(eggs().getPayload()).containsEntry("time", "08:00");
        clock.delegate = Clock.fixed(tuesday.atTime(8, 40).atZone(BUD).toInstant(), BUD);
        assertThat(eggs().getPayload()).containsEntry("time", "08:40");
    }

    @Test
    void testMeal_shouldReplaceOnlyTheMealMeant_whenOneOfTwoIsCorrected() {
        var conversation = conversations.conversation(user);
        String meal = "propose_meal {\"slot\":\"%s\",\"text\":\"két tojás [fake-meal:" + EGGS + "]\"%s}";
        var both = turn(user, conversation, "Reggeli és ebéd.", meal.formatted("breakfast", ""), meal.formatted("lunch", ""))
            .getActions();
        turn(user, conversation, "Mégis.", meal.formatted("breakfast", ",\"correction\":true"));
        // the two drafts run in parallel, so their order is not fixed
        assertThat(both).hasSize(2).allSatisfy(card -> assertThat(actions.confirm(user, card.getId(), null).getStatus())
            .isEqualTo("breakfast".equals(card.getPayload().get("slot")) ? "superseded" : "done"));
    }

    @Test
    void testMeal_shouldTouchTheShelfOnlyWithTheTap_whenTheFoodComesFromTheCatalog() {
        catalog.createFoodDefinition(user, "Zabkása próba", null);
        String oats = EGGS.replace("Tojás", "Zabkása próba").replace("\\\"db\\\"", "\\\"g\\\"").replace(":2,", ":80,");
        ChatAction card = propose(user, "propose_meal", "{\"text\":\"zabkása [fake-meal:" + oats + "]\"}");
        assertThat(card.getPayload().toString()).contains("source=pantry");
        assertThat(shelf.findAll()).noneMatch(i -> user.equals(i.getCreatedBy()));
        confirm(card);
        assertThat(shelf.findAll()).filteredOn(i -> user.equals(i.getCreatedBy())).hasSize(1);
    }

    /** The database keeps microseconds; a server clock with nanoseconds (Linux) must not tell two times for one tap. */
    @Test
    void testConfirm_shouldTellTheSameMoment_whenTheClockIsFinerThanTheDatabase() {
        // today, not this week's Tuesday: on a Monday that is tomorrow, and the recovery service (real clock) refuses
        // a start in the future
        clock.delegate = Clock.fixed(LocalDate.now(BUD).atTime(12, 0).atZone(BUD).toInstant().plusNanos(123_456_789), BUD);
        ChatAction card = propose(user, "propose_recovery", "{\"category\":\"ILLNESS\",\"estimate\":\"FEW_DAYS\"}");
        ChatAction done = actions.confirm(user, card.getId(), null);
        assertThat(done.getExecutedAt()).isNotNull();
        assertThat(actions.confirm(user, card.getId(), null).getExecutedAt()).isEqualTo(done.getExecutedAt());
    }
}
