package io.mrkuhne.mezo.feature.chataction.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import io.mrkuhne.mezo.feature.train.service.TrainService;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** The questions card and the custom workout card (mezo-r36n9.449): questions first, then a saved, undoable workout. */
@org.springframework.context.annotation.Import(ChatActionPlanIT.ClockConfig.class)
class ChatActionCustomWorkoutIT extends AbstractChatActionIT {

    private static final String[] DAY = {"Hét", "Kedd", "Sze", "Csü", "Pén", "Szo", "Vas"};

    @Autowired private TrainPopulator train;
    @Autowired private TrainService trainService;
    @Autowired private PlannedSkipService skips;
    @Autowired private ExerciseCatalogRepository catalog;
    @Autowired private WorkoutSessionRepository sessions;
    @Autowired private io.mrkuhne.mezo.feature.train.repository.MesocycleRepository mesos;

    private UUID user;
    private String press;
    private String fly;

    @BeforeEach
    void setUp() {
        user = users.populateUser("custom-" + UUID.randomUUID() + "@test.local");
        press = catalog.findBySlug("machine-chest-press").orElseThrow().getName();
        fly = catalog.findBySlug("cable-fly").orElseThrow().getName();
    }

    private void gymToday() {
        LocalDate day = today.today();
        int dow = day.getDayOfWeek().getValue() - 1;
        // the run's own settings rule a custom workout's recommendation: styled, techniques on
        var meso = train.createActiveMeso(user);
        meso.setTrainingStyle("balanced");
        meso.setTechniquesEnabled(true);
        mesos.save(meso);
        WorkoutSessionEntity s = train.createTemplateDay(user, meso.getId(), DAY[dow]);
        train.createExercise(user, s.getId(), "Evezés", 0);
        train.createGymSlot(user, dow, "17:30");
    }

    @SuppressWarnings("unchecked")
    private void answerQuestions(String effort) {
        ChatAction card = propose(user, "propose_questions", "{\"topic\":\"workout\"}");
        Map<String, Object> edited = new LinkedHashMap<>(card.getPayload());
        List<Map<String, Object>> qs = new ArrayList<>();
        for (Object o : (List<Object>) card.getPayload().get("questions")) {
            Map<String, Object> q = new LinkedHashMap<>((Map<String, Object>) o);
            q.put("answer", switch ((String) q.get("id")) {
                case "time" -> "60";
                case "feel" -> "ok";
                case "effort" -> effort;
                default -> "replace";
            });
            qs.add(q);
        }
        edited.put("questions", qs);
        ChatAction done = actions.confirm(user, card.getId(), edited);
        assertThat(done.getStatus()).isEqualTo("done");
        assertThat(done.getUndoUntil()).isNull();
    }

    private ChatAction workout(String extra) {
        return propose(user, "propose_custom_workout", "{\"name\":\"Mell\",\"exercises\":[{\"name\":\"" + press
            + "\",\"sets\":4},{\"name\":\"" + fly + "\"}]" + extra + "}");
    }

    @Test
    @SuppressWarnings("unchecked")
    void testQuestions_shouldAskAboutThePlannedWorkout_whenOneIsPlannedToday() {
        gymToday();
        ChatAction card = propose(user, "propose_questions", "{}");
        List<Map<String, Object>> qs = (List<Map<String, Object>>) card.getPayload().get("questions");
        assertThat(qs).extracting(q -> q.get("id")).containsExactly("time", "feel", "effort", "planned");
        assertThat((String) qs.get(3).get("text")).contains("17:30");
    }

    @Test
    @SuppressWarnings("unchecked")
    void testCustomWorkout_shouldTakeBareNames_whenTheModelSendsStrings() {
        answerQuestions("medium");
        ChatAction card = propose(user, "propose_custom_workout",
            "{\"name\":\"Mell\",\"exercises\":[\"" + press + "\",\"" + fly + "\"],\"replacesPlanned\":false}");
        List<Map<String, Object>> rows = (List<Map<String, Object>>) card.getPayload().get("exercises");
        assertThat(rows).extracting(r -> r.get("sets")).containsExactly(3, 3);
    }

    @org.springframework.beans.factory.annotation.Autowired private ChatActionPlanIT.SettableClock clock;

    @org.junit.jupiter.api.AfterEach
    void resetClock() {
        clock.delegate = java.time.Clock.systemUTC();
    }

    private void at(int day, int hour, int minute) {
        java.time.ZoneId bud = java.time.ZoneId.of("Europe/Budapest");
        clock.delegate = java.time.Clock.fixed(LocalDate.now(bud).plusDays(day).atTime(hour, minute).atZone(bud).toInstant(), bud);
    }

    @Test
    void testCustomWorkout_shouldStillSave_whenTappedLateTheSameDay() {
        at(0, 8, 0);
        answerQuestions("medium");
        ChatAction card = workout(",\"replacesPlanned\":false");
        at(0, 21, 30);
        assertThat(actions.confirm(user, card.getId(), null).getStatus()).isEqualTo("done");
    }

    @Test
    void testCustomWorkout_shouldNotSkipTomorrowsWorkout_whenTappedAfterMidnight() {
        at(0, 22, 30);
        answerQuestions("medium");
        ChatAction card = workout(",\"replacesPlanned\":true");
        at(1, 0, 30);
        ChatAction late = actions.confirm(user, card.getId(), null);
        assertThat(late.getStatus()).isEqualTo("expired");
        assertThat(trainService.listCustomWorkouts(user)).isEmpty();
    }

    @Test
    void testCustomWorkout_shouldNotBeDrafted_beforeTheQuestionsAreAnswered() {
        MessageResponse turn = turn(user, conversations.conversation(user), "Kérlek.",
            "propose_custom_workout {\"name\":\"Mell\",\"exercises\":[{\"name\":\"" + press + "\"}]}");
        assertThat(turn.getActions()).isNullOrEmpty();
    }

    @Test
    @SuppressWarnings("unchecked")
    void testCustomWorkout_shouldSaveSkipAndComeBack_whenConfirmedAndUndone() {
        gymToday();
        answerQuestions("hard");
        ChatAction card = workout(",\"replacesPlanned\":true,\"effort\":\"hard\"");
        List<Map<String, Object>> rows = (List<Map<String, Object>>) card.getPayload().get("exercises");
        assertThat(rows).hasSize(2);
        assertThat(rows.get(0)).containsEntry("sets", 4).containsEntry("repMax", 10).containsEntry("technique", "rest_drop");
        assertThat(rows.get(1)).containsEntry("sets", 3).containsEntry("repMax", 15).containsEntry("technique", "myo");
        assertThat(rows.stream().filter(r -> Boolean.TRUE.equals(r.get("challenge")))).hasSize(1);
        assertThat(card.getPayload()).containsEntry("replacesPlanned", true).containsKey("planned");

        ChatAction done = actions.confirm(user, card.getId(), null);
        assertThat(done.getStatus()).as("reason: %s", done.getReason()).isEqualTo("done");
        assertThat(done.getPayload()).containsKey("workoutId");
        assertThat(trainService.listCustomWorkouts(user)).singleElement()
            .satisfies(w -> assertThat(w.getExercises()).hasSize(2));
        LocalDate day = today.today();
        assertThat(skips.verdictsBetween(user, day, day)).hasSize(1);

        assertThat(actions.todayWorkout(user)).as("the Edzés page shows it on top").isNotNull()
            .satisfies(t -> assertThat(t.getId()).isEqualTo(card.getId()));
        actions.undo(user, card.getId());
        assertThat(trainService.listCustomWorkouts(user)).isEmpty();
        assertThat(skips.verdictsBetween(user, day, day)).isEmpty();
        assertThat(actions.todayWorkout(user)).as("undone: nothing waits").isNull();
    }

    @Test
    void testTodayWorkout_shouldBeGone_whenTheWorkoutIsDeletedOrAnotherDay() {
        answerQuestions("medium");
        ChatAction card = workout(",\"replacesPlanned\":false");
        ChatAction done = actions.confirm(user, card.getId(), null);
        assertThat(actions.todayWorkout(user)).isNotNull();
        at(1, 9, 0);
        assertThat(actions.todayWorkout(user)).as("tomorrow it is not today's").isNull();
        resetClock();
        trainService.deleteCustomWorkout(user, java.util.UUID.fromString((String) done.getPayload().get("workoutId")));
        assertThat(actions.todayWorkout(user)).as("deleted on the Egyedi edzés page").isNull();
    }

    @Test
    @SuppressWarnings("unchecked")
    void testCustomWorkout_shouldCarryNoTechnique_whenHeWantsItEasy() {
        answerQuestions("easy");
        ChatAction card = workout(",\"effort\":\"easy\"");
        List<Map<String, Object>> rows = (List<Map<String, Object>>) card.getPayload().get("exercises");
        assertThat(rows).allSatisfy(r -> assertThat(r.get("technique")).isNull())
            .allSatisfy(r -> assertThat(r.get("challenge")).isEqualTo(false));
    }

    @Test
    void testCustomWorkout_shouldAskInsteadOrOnTop_whenAWorkoutIsPlannedToday() {
        gymToday();
        answerQuestions("medium");
        MessageResponse turn = turn(user, conversations.conversation(user), "Kérlek.",
            "propose_custom_workout {\"name\":\"Mell\",\"exercises\":[{\"name\":\"" + press + "\"}]}");
        assertThat(turn.getActions()).isNullOrEmpty();
    }

    @Test
    void testCustomWorkout_shouldNotBeDrafted_whenAnExerciseIsUnknown() {
        answerQuestions("medium");
        MessageResponse turn = turn(user, conversations.conversation(user), "Kérlek.",
            "propose_custom_workout {\"name\":\"Mell\",\"exercises\":[{\"name\":\"Varázsnyomás\"}]}");
        assertThat(turn.getActions()).isNullOrEmpty();
    }

    @Test
    @SuppressWarnings("unchecked")
    void testCustomWorkout_shouldSaveHisEdit_whenConfirmedWithAnEdit() {
        answerQuestions("medium");
        ChatAction card = workout("");
        Map<String, Object> edited = new LinkedHashMap<>(card.getPayload());
        List<Map<String, Object>> rows = new ArrayList<>();
        for (Object o : (List<Object>) card.getPayload().get("exercises")) {
            rows.add(new LinkedHashMap<>((Map<String, Object>) o));
        }
        rows.getFirst().put("sets", 2);
        rows.getFirst().put("repMin", 12);
        rows.getFirst().put("repMax", 14);
        edited.put("exercises", rows);
        ChatAction done = actions.confirm(user, card.getId(), edited);
        assertThat(done.getStatus()).isEqualTo("done");
        assertThat(trainService.listCustomWorkouts(user).getFirst().getExercises().getFirst())
            .satisfies(e -> {
                assertThat(e.getWorkingSets()).isEqualTo(2);
                assertThat(e.getRepMin()).isEqualTo(12);
                assertThat(e.getRepMax()).isEqualTo(14);
            });
    }

    @Test
    void testCustomWorkout_shouldStay_whenItWasStartedSince() {
        answerQuestions("medium");
        ChatAction card = workout("");
        ChatAction done = actions.confirm(user, card.getId(), null);
        UUID id = UUID.fromString((String) done.getPayload().get("workoutId"));
        train.createWorkoutInstance(user, sessions.findById(id).orElseThrow(), today.today(), "active");

        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessageContaining("CHAT_ACTION");
        assertThat(trainService.listCustomWorkouts(user)).hasSize(1);
    }
}
