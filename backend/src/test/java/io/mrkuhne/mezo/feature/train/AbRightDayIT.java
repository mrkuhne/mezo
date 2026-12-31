package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MesoDayInput;
import io.mrkuhne.mezo.api.dto.MesoTemplateResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.RecoveryReturnRule;
import io.mrkuhne.mezo.api.dto.RecoveryCheckInRequest;
import io.mrkuhne.mezo.api.dto.RecoveryState;
import io.mrkuhne.mezo.api.dto.WorkoutTodayResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.capacity.entity.AdjustmentState;
import io.mrkuhne.mezo.feature.capacity.entity.DayAdjustmentEntity;
import io.mrkuhne.mezo.feature.capacity.port.CapacityTrainPort;
import io.mrkuhne.mezo.feature.capacity.repository.DayAdjustmentRepository;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.MoveSessionDay;
import io.mrkuhne.mezo.feature.companion.flags.service.rule.MissedWorkoutsRule;
import io.mrkuhne.mezo.feature.season.port.SeasonTrainPort;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.MesocycleReportService;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.fixture.AbBlock;
import io.mrkuhne.mezo.support.populator.PlannedSkipPopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.IntStream;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/**
 * Every date of a block that alternates two weeks opens the workout of its own week (mezo-r36n9.593, spec §3): by the
 * asked date, never by today. Week A = A · Kar 1 · B · Kar 2 · A, week B = B · Kar 1 · A · Kar 2 · B.
 */
class AbRightDayIT extends ApiIntegrationTest {

    private static final String REST = "Pihenőnap";
    private static final List<String> WEEK_A = List.of("A edzés", "Kar 1", "B edzés", "Kar 2", "A edzés", REST, REST);
    private static final List<String> WEEK_B = List.of("B edzés", "Kar 1", "A edzés", "Kar 2", "B edzés", REST, REST);

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private WorkoutService workouts;
    @Autowired private EffectivePlanService plans;
    @Autowired private WorkoutWindowQueryService windows;
    @Autowired private CapacityTrainPort capacity;
    @Autowired private SeasonTrainPort season;
    @Autowired private PlannedSkipService skips;
    @Autowired private MesocycleReportService reports;
    @Autowired private MissedWorkoutsRule missedWorkouts;
    @Autowired private DayAdjustmentRepository adjustments;
    @Autowired private MesocycleRepository mesocycles;
    @Autowired private WorkoutSessionRepository sessions;
    @Autowired private ExerciseRepository exercises;
    @Autowired private TrainPopulator train;
    @Autowired private PlannedSkipPopulator skipRows;
    @Autowired private RecoveryPeriodPopulator recoveries;

    private final LocalDate monday = AbBlock.thisMonday();
    private HttpHeaders auth;
    private UUID owner;

    @BeforeEach
    void signIn() {
        owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        auth = ownerAuthHeaders();
    }

    // ── his plan, every date ─────────────────────────────────────────────────────

    @Test
    void everyDayOfFourWeeksHoldsItsOwnWeeksWorkout() {
        startedWeeksAgo(1, AbBlock.days());
        IntStream.range(0, 5).forEach(d -> train.createGymSlot(owner, d, "17:30"));
        LocalDate start = monday.minusWeeks(1);
        LocalDate end = start.plusDays(27);

        Map<LocalDate, EffectivePlanService.PlannedSession> range = plans.plannedSessions(owner, start, end);
        Map<LocalDate, List<WorkoutWindowQueryService.Window>> labels = windows.windowsFor(owner, start, end);
        for (int i = 0; i < 28; i++) {
            LocalDate date = start.plusDays(i);
            String expected = (i / 7 % 2 == 0 ? WEEK_A : WEEK_B).get(i % 7);
            assertThat(workouts.findPlannedTemplateForDate(owner, date)).as("%s", date).map(WorkoutSessionEntity::getType)
                .contains(expected);
            if (REST.equals(expected)) {
                assertThat(range).doesNotContainKey(date);
                assertThat(capacity.plannedTemplate(owner, date)).isEmpty();
            } else {
                assertThat(range.get(date).template().getType()).as("%s", date).isEqualTo(expected);
                assertThat(capacity.plannedTemplate(owner, date)).contains(range.get(date).template().getId());
                assertThat(labels.get(date)).extracting(WorkoutWindowQueryService.Window::label).containsExactly(expected);
            }
        }
    }

    @Test
    void theLightWeekRunsOnTheADays() {
        startedWeeksAgo(6, AbBlock.days());
        assertThat(week(monday)).isEqualTo(WEEK_A);
    }

    @Test
    void todayOpensThisWeeksWorkout() {
        startedWeeksAgo(1, AbBlock.days());
        String expected = WEEK_B.get(LocalDate.now().getDayOfWeek().getValue() - 1);

        WorkoutTodayResponse today = getForBody("/api/train/workouts/today", auth, HttpStatus.OK, WorkoutTodayResponse.class);

        if (REST.equals(expected)) {
            assertThat(today.getTemplateSessionId()).isNull();
        } else {
            assertThat(sessions.findById(today.getTemplateSessionId()).orElseThrow())
                .satisfies(s -> assertThat(s.getType()).isEqualTo(expected))
                .satisfies(s -> assertThat(s.getWeekVariant()).isEqualTo("B"));
        }
    }

    // ── a move, a skip, a pause ──────────────────────────────────────────────────

    @Test
    void aMoveInTheBWeekStaysInThatWeek() {
        startedWeeksAgo(1, AbBlock.days());
        LocalDate saturday = monday.plusDays(5);
        UUID mondaysB = workouts.findPlannedTemplateForDate(owner, monday).orElseThrow().getId();
        MoveSessionDay move = new MoveSessionDay(mondaysB, monday, saturday);
        DayAdjustmentEntity row = new DayAdjustmentEntity();
        row.setCreatedBy(owner);
        row.setDate(move.day());
        row.setKind(move.kind().name());
        row.setPayload(move.toMap());
        row.setBundleId(UUID.randomUUID());
        row.setState(AdjustmentState.ACTIVE.wire());
        row.setClientRef(UUID.randomUUID());
        adjustments.saveAndFlush(row);

        assertThat(week(monday)).containsExactly("—", "Kar 1", "A edzés", "Kar 2", "B edzés", "B edzés", REST);
        assertThat(week(monday.plusWeeks(1))).isEqualTo(WEEK_A);
        assertThat(week(monday.minusWeeks(1))).isEqualTo(WEEK_A);
    }

    @Test
    void aSkipInTheBWeekLeavesTheOtherWeeksAlone() {
        startedWeeksAgo(1, AbBlock.days());
        LocalDate wednesday = monday.plusDays(2);
        skipRows.create(owner, wednesday, PlannedSkipEntity.Kind.GYM, null, null, null, PlannedSkipEntity.Reason.NONE);

        assertThat(workouts.findPlannedTemplateForDateUnlessSkipped(owner, wednesday)).isEmpty();
        assertThat(workouts.findPlannedTemplateForDate(owner, wednesday)).map(WorkoutSessionEntity::getType).contains("A edzés");
        assertThat(workouts.findPlannedTemplateForDateUnlessSkipped(owner, wednesday.plusWeeks(1)))
            .map(WorkoutSessionEntity::getType).contains("B edzés");
    }

    @Test
    void afterAPauseTheWeekHeLeftComesBack() {
        MesocycleResponse run = startedWeeksAgo(4, AbBlock.days()); // week 5 by the calendar: an A week
        MesocycleEntity paused = mesocycles.findById(run.getId()).orElseThrow();
        paused.setStatus("paused");
        paused.setPausedOn(monday.minusWeeks(3).plusDays(1));
        paused.setPausedWeek(2);
        mesocycles.saveAndFlush(paused);

        MesocycleResponse back = postForBody("/api/train/mesocycles/" + run.getId() + "/resume", null, auth, HttpStatus.OK,
            MesocycleResponse.class);

        assertThat(back.getCurrentWeek()).isEqualTo(2);
        assertThat(week(monday)).isEqualTo(WEEK_B);
        assertThat(week(monday.plusWeeks(1))).isEqualTo(WEEK_A);
    }

    // ── a weekday that trains in one of the weeks only ───────────────────────────

    @Test
    void aWeekdayTheOtherWeekTrainsOnIsRestHere() {
        startedWeeksAgo(1, AbBlock.fridayOffInB());
        IntStream.range(0, 5).forEach(d -> train.createGymSlotAt(owner, d, "17:30", Instant.now().minus(60, ChronoUnit.DAYS)));
        LocalDate fridayB = monday.plusDays(4);
        LocalDate fridayA = fridayB.minusWeeks(1);

        assertThat(windows.windowsFor(owner, fridayB)).as("no gym time on a day this week rests on").isEmpty();
        assertThat(windows.windowsFor(owner, fridayA)).hasSize(1);
        assertThat(capacity.gymPlanned(owner, fridayB)).isFalse();
        assertThat(capacity.gymPlanned(owner, fridayA)).isTrue();
        assertThat(season.plannedSessions(owner, fridayA, fridayB)).containsKey(fridayA).doesNotContainKey(fridayB);
    }

    @Test
    void aRestDayOfTheWeekIsNoMissedWorkout() {
        startedWeeksAgo(1, AbBlock.fridayOffInB());
        IntStream.range(0, 5).forEach(d -> train.createGymSlotAt(owner, d, "17:30", Instant.now().minus(60, ChronoUnit.DAYS)));
        LocalDate fridayB = monday.plusDays(4);
        LocalDate fridayA = fridayB.minusWeeks(1);

        var missed = missedWorkouts.evaluate(owner, monday.plusDays(6)).payload();

        assertThat(missed).isNotNull();
        assertThat(missed.toString()).contains(fridayA.toString()).doesNotContain(fridayB.toString());
    }

    @Test
    void aProtectedWeekCountsItsOwnDaysOnly() {
        startedWeeksAgo(1, AbBlock.fridayOffInB());
        recoveries.ended(owner, PlannedSkipEntity.Reason.ILLNESS, monday.minusWeeks(1), monday.plusDays(6));

        assertThat(skips.verdictsBetween(owner, monday.minusWeeks(1), monday.plusDays(6)))
            .extracting(v -> (int) ChronoUnit.DAYS.between(monday, v.row().date()))
            .containsExactly(-7, -6, -5, -4, -3, 0, 1, 2, 3);
    }

    // ── the closing report ───────────────────────────────────────────────────────

    @Test
    void theReportCountsEveryWeekByItsOwnPlan() {
        MesocycleResponse run = startedWeeksAgo(1, AbBlock.fridayOffInB());
        close(run);
        assertThat(reports.getReport(owner, run.getId()).getAdherence().getPlannedSessions()).as("5 + 4").isEqualTo(9);
    }

    @Test
    void anExcusedDayCountsOnlyWhereItsWeekTrains() {
        MesocycleResponse run = startedWeeksAgo(2, AbBlock.fridayOffInB()); // A, B, A
        for (LocalDate friday : List.of(monday.minusWeeks(2).plusDays(4), monday.minusWeeks(1).plusDays(4))) {
            skipRows.create(owner, friday, PlannedSkipEntity.Kind.GYM, null, null, null, PlannedSkipEntity.Reason.ILLNESS);
        }
        close(run);
        assertThat(reports.getReport(owner, run.getId()).getAdherence().getPlannedSessions()).as("5 + 4 + 5, less A's Friday")
            .isEqualTo(13);
    }

    // ── what never touches an A–B block ──────────────────────────────────────────

    @Test
    void theLightWeekIsNeverOfferedEarlier() {
        startedWeeksAgo(1, AbBlock.days());
        assertThat(capacity.deloadMondays(owner)).isEmpty();
    }

    @Test
    void aOneWeekBlocksLightWeekStillIs() {
        startedWeeksAgo(1, List.of(MesoDayInput.builder().day("Hét").type("A").muscle("")
            .exercises(AbBlock.Workout.A.exercises()).build()));
        assertThat(capacity.deloadMondays(owner)).containsExactly(monday.plusWeeks(5));
    }

    /** One set less per group after a long illness (STEP_BACK): the same on every day the workout stands on. */
    @Test
    void theStepBackAfterAnIllnessKeepsTheCopiesEqual() {
        MesocycleResponse run = startedWeeksAgo(3, AbBlock.days());
        recoveries.open(owner, PlannedSkipEntity.Reason.INJURY, LocalDate.now().minusDays(12),
            io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity.Estimate.UNKNOWN);

        RecoveryState better = postForBody("/api/train/recovery/check-in",
            new RecoveryCheckInRequest().answer(RecoveryCheckInRequest.AnswerEnum.BETTER), auth, HttpStatus.OK,
            RecoveryState.class);

        assertThat(better.getPeriod().getReturn().getRule()).isEqualTo(RecoveryReturnRule.STEP_BACK);
        assertThat(sets(run.getId(), "Húzódzkodás")).containsExactly(2, 2, 2);
        assertThat(mesocycles.findById(run.getId()).orElseThrow().getStartDate().getDayOfWeek())
            .isEqualTo(java.time.DayOfWeek.MONDAY);

        postForBody("/api/train/recovery/undo-better", null, auth, HttpStatus.OK, RecoveryState.class);
        assertThat(sets(run.getId(), "Húzódzkodás")).containsExactly(3, 3, 3);
    }

    // ── helpers ──────────────────────────────────────────────────────────────────

    private MesocycleResponse startedWeeksAgo(int weeksAgo, List<MesoDayInput> days) {
        MesoTemplateResponse t = postForBody("/api/train/meso-templates", AbBlock.template(7, days), auth, HttpStatus.OK,
            MesoTemplateResponse.class);
        return postForBody("/api/train/meso-templates/" + t.getId() + "/start", MesoTemplateStartRequest.builder()
            .startDate(monday.minusWeeks(weeksAgo)).status(MesoTemplateStartRequest.StatusEnum.ACTIVE).build(), auth,
            HttpStatus.OK, MesocycleResponse.class);
    }

    private void close(MesocycleResponse run) {
        postForBody("/api/train/mesocycles/" + run.getId() + "/close", Map.of(), auth, HttpStatus.OK, MesocycleResponse.class);
    }

    private List<String> week(LocalDate from) {
        return IntStream.range(0, 7).mapToObj(d -> workouts.findPlannedTemplateForDate(owner, from.plusDays(d))
            .map(WorkoutSessionEntity::getType).orElse("—")).toList();
    }

    private List<Integer> sets(UUID meso, String exercise) {
        List<UUID> days = sessions.findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(owner, List.of(meso)).stream()
            .filter(s -> s.getTemplateSessionId() == null).map(WorkoutSessionEntity::getId).toList();
        return exercises.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(owner, days).stream()
            .filter(e -> exercise.equals(e.getName())).map(ExerciseEntity::getWorkingSets).toList();
    }
}
