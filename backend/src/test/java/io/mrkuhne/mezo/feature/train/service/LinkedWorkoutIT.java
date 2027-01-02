package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.ExerciseTechniqueUpdateRequest;
import io.mrkuhne.mezo.api.dto.GymExerciseInput;
import io.mrkuhne.mezo.api.dto.ProgressionSignal;
import io.mrkuhne.mezo.api.dto.RecordBaselineDay;
import io.mrkuhne.mezo.api.dto.TodayExercise;
import io.mrkuhne.mezo.api.dto.WeekProposalDecisionRequest;
import io.mrkuhne.mezo.api.dto.WeekProposalLineDecision;
import io.mrkuhne.mezo.api.dto.WorkoutExerciseChangeRequest;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesoWeekProposalEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.json.WeekProposalLineJson;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesoWeekProposalRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.fixture.AbWorkout;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/**
 * One workout on several days of a block that alternates two weeks stays one workout (spec 2026-12-30 §3,
 * mezo-r36n9.593): whatever changes on one of its days changes on all, its history is one, and only a copy the owner
 * separates goes its own way.
 */
class LinkedWorkoutIT extends AbstractIntegrationTest {

    private static final String ROW = "Evezés";
    private static final String CURL = "Bicepsz hajlítás";

    @Autowired TrainService trainService;
    @Autowired WorkoutService workoutService;
    @Autowired WorkoutExerciseChangeService changeService;
    @Autowired ExerciseTechniqueService techniqueService;
    @Autowired MesocycleDayRenameService renameService;
    @Autowired TechniquePlanService techniquePlans;
    @Autowired WeekProposalDecisionService decisions;
    @Autowired SlotHistoryResolver histories;
    @Autowired TrainPopulator train;
    @Autowired DatabasePopulator databasePopulator;
    @Autowired MesocycleRepository mesocycleRepository;
    @Autowired ExerciseRepository exerciseRepository;
    @Autowired ExerciseCatalogRepository catalogRepository;
    @Autowired WorkoutSessionRepository sessions;
    @Autowired MesoWeekProposalRepository proposalRepository;

    private UUID owner;

    @BeforeEach
    void setUp() {
        owner = databasePopulator.populateUser("ab-linked@test.local");
    }

    private final class Workout extends AbWorkout {
        Workout(MesocycleEntity run, String places, Object... exercises) {
            super(new Store(owner, train, sessions, exerciseRepository), run, places, exercises);
        }

        /** The exercise's catalogue row on all its days: only a catalogue exercise can carry a technique. */
        Workout from(int exercise, String slug) {
            UUID id = catalogRepository.findBySlug(slug).orElseThrow().getId();
            for (int d = 0; d < days.size(); d++) {
                ExerciseEntity e = on(d).get(exercise);
                e.setCatalogId(id);
                e.setType("isolation");
                train.save(e);
            }
            return this;
        }

        List<List<String>> names() {
            return java.util.stream.IntStream.range(0, days.size())
                .mapToObj(d -> on(d).stream().map(ExerciseEntity::getName).toList()).toList();
        }
    }

    private MesocycleEntity run(int week) {
        return mesocycleRepository.saveAndFlush(
            train.activeMesoStartedWeeksAgo(owner, week - 1, 7, Rounds.curve(List.of(), 7, 0)));
    }

    private MesocycleEntity styledRun(int week) {
        MesocycleEntity run = run(week);
        run.setTrainingStyle("balanced");
        run.setTechniquesEnabled(true);
        return mesocycleRepository.saveAndFlush(run);
    }

    // ── his edits ────────────────────────────────────────────────────────────────────────────────

    @Test
    void aSavedDayIsSavedOnEveryDayOfTheWorkout() {
        MesocycleEntity run = run(1);
        Workout a = new Workout(run, "A1 A5 B3", ROW, "back", 3, CURL, "biceps", 3);
        Workout other = new Workout(run, "A3 B1 B5", ROW, "back", 3);
        List<UUID> firstRows = a.rows.stream().map(r -> r.get(0).getId()).toList();

        save(run, a, 0, null, input(CURL, "biceps", 4), input(ROW, "back", 5));

        assertThat(a.names()).containsOnly(List.of(CURL, ROW));
        assertThat(a.sets(0)).containsExactly(5, 5, 5);       // the same rows, moved: their ids and history stay
        assertThat(List.of(a.on(0).get(1).getId(), a.on(1).get(1).getId(), a.on(2).get(1).getId())).isEqualTo(firstRows);
        assertThat(other.sets(0)).containsExactly(3, 3, 3);   // another workout with the same exercise is not touched

        save(run, a, 1, null, input("Húzódzkodás", "back", 3));

        assertThat(a.names()).containsOnly(List.of("Húzódzkodás"));
    }

    @Test
    void aSeparateCopyGoesItsOwnWay() {
        MesocycleEntity run = run(1);
        Workout a = new Workout(run, "A1 A5 B3", ROW, "back", 3);

        save(run, a, 1, UUID.randomUUID(), input(ROW, "back", 4));

        assertThat(a.sets(0)).containsExactly(3, 4, 3);
        UUID own = sessions.findById(a.days.get(1).getId()).orElseThrow().getWorkoutKey();
        assertThat(own).isNotNull().isNotEqualTo(a.key);

        save(run, a, 0, null, input(ROW, "back", 5));

        assertThat(a.sets(0)).containsExactly(5, 4, 5);
    }

    @Test
    void aSeparateCopyOfADayThatRepeatsEveryWeekStaysAPlainDay() {
        MesocycleEntity run = run(1);
        WorkoutSessionEntity day = train.createWorkoutSession(owner, run.getId(), "Hét", "gym", 0, "active");
        train.createExercise(owner, day.getId(), ROW, 0);

        trainService.replaceDayExercises(owner, run.getId(), day.getId(), List.of(input(ROW, "back", 4)),
            UUID.randomUUID());

        assertThat(sessions.findById(day.getId()).orElseThrow().getWorkoutKey()).isNull();
    }

    @Test
    void aDayTakesAnotherWorkoutOfTheBlock() {
        MesocycleEntity run = run(2);
        Workout a = new Workout(run, "A1 A5 B3", ROW, "back", 3);
        Workout b = new Workout(run, "A3 B1", CURL, "biceps", 3);
        renameService.rename(owner, run.getId(), b.days.get(0).getId(), "Kar 1");
        WorkoutSessionEntity past = a.done(run, 1).get(1);

        save(run, a, 1, b.key, input(CURL, "biceps", 4));

        WorkoutSessionEntity moved = sessions.findById(a.days.get(1).getId()).orElseThrow();
        assertThat(moved.getWorkoutKey()).isEqualTo(b.key);
        assertThat(moved.getType()).isEqualTo("Kar 1");
        assertThat(a.names()).containsExactly(List.of(ROW), List.of(CURL), List.of(ROW));
        assertThat(b.sets(0)).as("one workout: the list is saved on all its days").containsExactly(4, 4);
        assertThat(a.on(1)).extracting(ExerciseEntity::getWorkingSets).containsExactly(4);
        assertThat(sessions.findById(past.getId()).orElseThrow().getTemplateSessionId())
            .as("what he trained there stays the day's").isEqualTo(moved.getId());
    }

    @Test
    void anEmptiedDayIsOnlyItsOwnRest() {
        MesocycleEntity run = run(1);
        Workout a = new Workout(run, "A1 A5 B3", ROW, "back", 3);

        save(run, a, 1, UUID.randomUUID());

        assertThat(a.names()).containsExactly(List.of(ROW), List.of(), List.of(ROW));
        assertThat(sessions.findById(a.days.get(1).getId()).orElseThrow().getWorkoutKey()).isNull();
    }

    /** The block's label counts the workouts a week; a day taken out or put back changes it (mezo-r36n9.623). */
    @Test
    void theLabelCountsTheWorkoutsOfBothWeeks() {
        MesocycleEntity run = run(1);
        run.setSplit("Teljes test · 3×/hét");
        mesocycleRepository.saveAndFlush(run);
        Workout a = new Workout(run, "A1 A5 B3", ROW, "back", 3);
        new Workout(run, "A3 B1 B5", CURL, "biceps", 3);
        UUID key = a.days.get(0).getWorkoutKey();

        save(run, a, 1, UUID.randomUUID());
        assertThat(mesocycleRepository.findById(run.getId()).orElseThrow().getSplit())
            .isEqualTo("Teljes test · A héten 2×, B héten 3×");

        save(run, a, 1, key, input(ROW, "back", 3));
        assertThat(mesocycleRepository.findById(run.getId()).orElseThrow().getSplit()).isEqualTo("Teljes test · 3×/hét");
    }

    @Test
    void aRunningWorkoutKeepsEveryDayOfItsPlan() {
        MesocycleEntity run = run(1);
        Workout a = new Workout(run, "A1 A5 B3", ROW, "back", 3);
        train.createWorkoutInstance(owner, a.days.get(0), LocalDate.now(), "active");

        // the change is asked for on another day, but it would take the rows from under the running workout
        assertThatThrownBy(() -> save(run, a, 1, null, input("Húzódzkodás", "back", 3)))
            .isInstanceOf(SystemRuntimeErrorException.class);

        assertThat(a.names()).containsOnly(List.of(ROW));
    }

    @Test
    void aNameIsTheWorkoutsName() {
        MesocycleEntity run = run(1);
        Workout a = new Workout(run, "A1 A5 B3", ROW, "back", 3);
        Workout b = new Workout(run, "A3 B1 B5", CURL, "biceps", 3);

        renameService.rename(owner, run.getId(), a.days.get(1).getId(), "Nagy A");

        assertThat(a.days).extracting(d -> sessions.findById(d.getId()).orElseThrow().getType())
            .containsOnly("Nagy A");
        assertThat(b.days).extracting(d -> sessions.findById(d.getId()).orElseThrow().getType()).doesNotContain("Nagy A");
    }

    @Test
    void aTechniqueIsOnEveryDay() {
        MesocycleEntity run = styledRun(1);
        Workout a = new Workout(run, "A1 A5 B3", "Cable Fly", "chest-mid", 3, "Pec Deck", "chest-mid", 3)
            .from(0, "cable-fly").from(1, "pec-deck");

        technique(run, a.rows.get(0).get(0), io.mrkuhne.mezo.api.dto.Technique.REST_DROP, true);
        assertThat(a.days.stream().map(d -> a.on(a.days.indexOf(d)).get(0)).toList())
            .allSatisfy(e -> {
                assertThat(e.getTechnique()).isEqualTo("rest_drop");
                assertThat(e.getTechniqueSource()).isEqualTo("owner");
                assertThat(e.isChallenge()).isTrue();
            });

        // one challenge a day: it moves on every day
        technique(run, a.rows.get(1).get(1), io.mrkuhne.mezo.api.dto.Technique.NONE, true);
        for (int d = 0; d < 3; d++) {
            assertThat(a.on(d)).extracting(ExerciseEntity::isChallenge).containsExactly(false, true);
        }
    }

    @Test
    void aChangeKeptForTheBlockIsKeptOnEveryDay() {
        MesocycleEntity run = run(1);
        Workout a = new Workout(run, "A1 A5 B3", ROW, "back", 3, CURL, "biceps", 3);
        WorkoutSessionEntity open = train.createWorkoutInstance(owner, a.days.get(1), LocalDate.now(), "active");

        changeService.change(owner, open.getId(), change("Húzódzkodás", a.rows.get(1).get(0).getId()));
        changeService.change(owner, open.getId(), change("Tárogatás", null));
        changeService.addPlanWorkingSets(owner, open.getId(), a.rows.get(1).get(1).getId(), 1);

        assertThat(a.names()).allSatisfy(n -> assertThat(n).startsWith("Húzódzkodás", CURL).contains("Tárogatás"));
        assertThat(a.names().get(0)).isEqualTo(a.names().get(1)).isEqualTo(a.names().get(2));
        assertThat(a.sets(1)).containsExactly(4, 4, 4);
    }

    // ── what the server writes and reads ────────────────────────────────────────────────────────

    @Test
    void aKeptWeightHoldsOnBothDaysOfTheWeek() {
        MesocycleEntity run = run(2);
        run.setWeeklyReviewMode("manual");
        run = mesocycleRepository.saveAndFlush(run);
        Workout a = new Workout(run, "A1 B1 B5", ROW, "back", 3);
        a.done(run, 1);
        workoutService.getToday(owner, a.days.get(1).getId());

        MesoWeekProposalEntity p = proposalRepository.findWeekly(owner, run.getId(), 2).orElseThrow();
        WeekProposalLineJson weight = p.getLines().stream().filter(l -> "weight".equals(l.kind())).findFirst().orElseThrow();
        decisions.decide(owner, run.getId(), p.getId(), new WeekProposalDecisionRequest().decisions(List.of(
            new WeekProposalLineDecision().lineId(weight.id()).decision(WeekProposalLineDecision.DecisionEnum.KEPT))));

        for (int d : List.of(1, 2)) {
            TodayExercise e = workoutService.getToday(owner, a.days.get(d).getId()).getExercises().get(0);
            assertThat(e.getProgression().getLever()).as("day %s", d).isEqualTo(ProgressionSignal.LeverEnum.HOLD);
            assertThat(e.getProgression().getTargetWeightKg()).isEqualByComparingTo("60");
        }
    }

    @Test
    void theHistoryOfAWorkoutIsOneOnAllItsDays() {
        MesocycleEntity run = run(2);
        Workout a = new Workout(run, "A1 B3", ROW, "back", 3);
        WorkoutSessionEntity monday = a.done(run, 1).get(0);

        SlotHistory alone = history(a, 1);

        assertThat(alone.scope()).isEqualTo(SlotHistory.Scope.SHARED);   // two days, but one workout
        assertThat(alone.day()).extracting(SlotHistory.Instance::id).containsExactly(monday.getId());

        Workout b = new Workout(run, "A3 B1", ROW, "back", 3);
        renameService.rename(owner, run.getId(), b.days.get(0).getId(), "Kar 1");
        WorkoutSessionEntity wednesday = b.done(run, 1).get(0);

        SlotHistory split = history(a, 1);

        assertThat(split.scope()).isEqualTo(SlotHistory.Scope.DAY);
        assertThat(split.source()).isEqualTo(SlotHistory.Source.DAY);
        assertThat(split.day()).extracting(SlotHistory.Instance::id).containsExactly(monday.getId());
        assertThat(split.shared()).extracting(SlotHistory.Instance::id)
            .containsExactly(wednesday.getId(), monday.getId());
        // one record per workout, each on its day of the same week, in week order
        assertThat(split.days()).extracting(SlotHistory.DayBest::templateSessionId)
            .containsExactly(b.days.get(1).getId(), a.days.get(1).getId());
        assertThat(split.days()).extracting(SlotHistory.DayBest::current).containsExactly(false, true);
        assertThat(split.days()).extracting(SlotHistory.DayBest::best).doesNotContainNull();
        assertThat(split.toBaseline().getDays()).extracting(RecordBaselineDay::getWorkout).containsExactly("Kar 1", "gym");
    }

    @Test
    void theTechniquesOfAWeekArePlannedOncePerWorkout() {
        MesocycleEntity run = styledRun(1);
        Workout a = new Workout(run, "A1 A5 B3", "Cable Fly", "chest-mid", 3).from(0, "cable-fly");
        Workout b = new Workout(run, "B1", "Pec Deck", "chest-mid", 3).from(0, "pec-deck");
        train.createScheduleSlot(owner, 4, "18:00", 90, "training");   // Friday

        TechniquePlanner.Input weekA = techniquePlans.snapshotRun(owner, run, 3, Map.of(a.rows.get(0).get(0).getId(), 4));
        assertThat(weekA.days()).singleElement().satisfies(d -> {
            assertThat(d.dayIndex()).isZero();
            assertThat(d.sportDay()).isTrue();   // one of its days is a sport day
            assertThat(d.rows()).extracting(TechniquePlanner.PlanRow::workingSets).containsExactly(4);
        });
        assertThat(techniquePlans.snapshotRun(owner, run, 4, null).days())
            .extracting(d -> d.rows().get(0).id())
            .containsExactly(b.rows.get(0).get(0).getId(), a.rows.get(2).get(0).getId());

        // the projection names the exercise on every day it comes
        List<TechniquePlanner.Week> weeks = techniquePlans.projectRun(owner, run);
        assertThat(weeks.get(2).challenges()).extracting(TechniquePlanner.Pick::dayIndex).containsExactly(0, 4);
        assertThat(weeks.get(1).challenges()).extracting(TechniquePlanner.Pick::dayIndex).containsExactly(7, 9);
    }

    @Test
    void theFirstWeeksChallengeStandsOnEveryDay() {
        MesocycleEntity run = styledRun(1);
        Workout a = new Workout(run, "A1 A5 B3", "Cable Fly", "chest-mid", 3).from(0, "cable-fly");
        Workout b = new Workout(run, "B1", "Pec Deck", "chest-mid", 3).from(0, "pec-deck");

        techniquePlans.placeStartChallenges(owner, run);

        for (int d = 0; d < 3; d++) {
            assertThat(a.on(d).get(0).isChallenge()).isTrue();
            assertThat(a.on(d).get(0).getTechniqueSource()).isEqualTo("planner");
        }
        assertThat(b.on(0).get(0).isChallenge()).isFalse();   // its own week's review decides
    }

    @Test
    void aNewPriorityMovesTheRunningWeeksWorkoutsEverywhere() {
        MesocycleEntity run = run(1);
        Workout twice = new Workout(run, "A1 A5 B3", ROW, "back", 3);
        Workout once = new Workout(run, "A3 B1 B5", "Húzódzkodás", "back", 3);
        new Workout(run, "B2", "Lehúzás", "back", 3);   // the other week's own workout

        trainService.updateMusclePriorities(owner, run.getId(), Map.of("back", "emphasize"), null);

        // week A: 3 + 3 + 3 = 9 sets, the band starts at 14; every step keeps the days of a workout equal
        assertThat(twice.sets(0)).containsOnly(twice.sets(0).get(0));
        assertThat(once.sets(0)).containsOnly(once.sets(0).get(0));
        assertThat(2 * twice.sets(0).get(0) + once.sets(0).get(0)).isGreaterThanOrEqualTo(14);
        MesoWeekProposalEntity p = proposalRepository.findAll().stream()
            .filter(x -> MesoWeekProposalEntity.KIND_TIER_CHANGE.equals(x.getKind())).findFirst().orElseThrow();
        assertThat(p.getGroups()).singleElement().satisfies(g -> {
            assertThat(g.setsBefore()).isEqualTo(9);
            assertThat(g.setsAfter()).isEqualTo(2 * twice.sets(0).get(0) + once.sets(0).get(0));
        });
        assertThat(p.getLines()).extracting(WeekProposalLineJson::exerciseName).doesNotContain("Lehúzás")
            .doesNotHaveDuplicates();
    }

    // ── helpers ──────────────────────────────────────────────────────────────────────────────────

    private void save(MesocycleEntity run, Workout w, int day, UUID workout, GymExerciseInput... exercises) {
        trainService.replaceDayExercises(owner, run.getId(), w.days.get(day).getId(), Arrays.asList(exercises), workout);
    }

    private static GymExerciseInput input(String name, String muscle, int sets) {
        return GymExerciseInput.builder().name(name).muscle(muscle).warmupSets(1).workingSets(sets).repMin(6).repMax(8)
            .targetRIR(1).type(GymExerciseInput.TypeEnum.COMPOUND).build();
    }

    private void technique(MesocycleEntity run, ExerciseEntity e, io.mrkuhne.mezo.api.dto.Technique t, boolean challenge) {
        techniqueService.update(owner, run.getId(), e.getId(),
            ExerciseTechniqueUpdateRequest.builder().technique(t).challenge(challenge).build());
    }

    private static WorkoutExerciseChangeRequest change(String name, UUID replaces) {
        return WorkoutExerciseChangeRequest.builder().name(name).muscle("back")
            .type(WorkoutExerciseChangeRequest.TypeEnum.COMPOUND).warmupSets(1).workingSets(3).repMin(8).repMax(10)
            .targetRIR(1).scope(WorkoutExerciseChangeRequest.ScopeEnum.MESO).replacesExerciseId(replaces).build();
    }

    private SlotHistory history(Workout w, int day) {
        ExerciseEntity e = w.rows.get(day).get(0);
        return histories.load(owner, List.of(new SlotHistoryResolver.Slot(w.days.get(day), e))).get(e.getId());
    }
}
