package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.train.entity.MesoWeekProposalEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.MuscleGroupVolumeLogEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.json.WeekProposalGroupJson;
import io.mrkuhne.mezo.feature.train.entity.json.WeekProposalLineJson;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesoWeekProposalRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.MuscleGroupVolumeLogRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.fixture.AbWorkout;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/**
 * The weekly review of a block that alternates an A and a B week (spec 2026-12-30 §3, mezo-r36n9.593): only the coming
 * week's workouts are touched, each judged by the last time it was planned, one raise reaches every day of the workout,
 * and the heavier of the two weeks keeps the ceiling.
 */
class WeekProposalAbIT extends AbstractIntegrationTest {

    @Autowired WorkoutService workoutService;
    @Autowired WeekProposalService proposals;
    @Autowired VolumeArcService arcs;
    @Autowired TrainPopulator train;
    @Autowired DatabasePopulator databasePopulator;
    @Autowired MesocycleRepository mesocycleRepository;
    @Autowired ExerciseRepository exerciseRepository;
    @Autowired WorkoutSessionRepository sessions;
    @Autowired TrainService trainService;
    @Autowired MesoWeekProposalRepository proposalRepository;
    @Autowired MuscleGroupVolumeLogRepository volumeRepo;

    private UUID owner;

    @BeforeEach
    void setUp() {
        owner = databasePopulator.populateUser("ab-review@test.local");
    }

    private final class Workout extends AbWorkout {
        Workout(MesocycleEntity run, String places, Object... exercises) {
            super(new Store(owner, train, sessions, exerciseRepository), run, places, exercises);
        }
    }

    private MesocycleEntity run(int week, String... priorities) {
        MesocycleEntity run = train.activeMesoStartedWeeksAgo(owner, week - 1, 7, Rounds.curve(List.of(), 7, 0));
        Map<String, String> tiers = new java.util.HashMap<>();
        for (int i = 0; i < priorities.length; i += 2) {
            tiers.put(priorities[i], priorities[i + 1]);
        }
        run.setMusclePriorities(tiers);
        return mesocycleRepository.saveAndFlush(run);
    }

    // ── who grows, and when ──────────────────────────────────────────────────────────────────────

    @Test
    void theFirstRoundIsTheBase() {
        MesocycleEntity run = run(2, "back", "emphasize");
        Workout a = new Workout(run, "A1 A5 B3", "Evezés", "back", 3);
        a.done(run, 1);

        workoutService.getToday(owner, null);

        assertThat(a.sets(0)).containsExactly(3, 3, 3);
        assertThat(setLines(weekly(run, 2))).isEmpty();
        assertThat(change(run, "back")).isEqualTo("tart (3)");
        assertThat(ledger(run, "back")).isEqualTo(3);   // the running B week, not the six of week A
    }

    @Test
    void oneRaiseReachesEveryDayOfTheWorkout() {
        MesocycleEntity run = run(3, "back", "grow");
        Workout twice = new Workout(run, "A1 A5 B3", "Evezés", "back", 3);
        Workout once = new Workout(run, "A3 B1 B5", "Húzódzkodás", "back", 3);
        twice.done(run, 2);
        once.done(run, 2);

        workoutService.getToday(owner, null);

        // a step of one goes to the workout that comes once this week; it stays the same exercise on all three days
        assertThat(once.sets(0)).containsExactly(4, 4, 4);
        assertThat(twice.sets(0)).containsExactly(3, 3, 3);
        assertThat(setLines(weekly(run, 3))).singleElement().satisfies(l -> {
            assertThat(l.exerciseId()).isEqualTo(once.rows.get(0).get(0).getId());
            assertThat(l.dayIndex()).isEqualTo(2);
            assertThat(l.dayName()).isEqualTo("Sze");
            assertThat(l.from()).isEqualTo(3);
            assertThat(l.to()).isEqualTo(4);
        });
        assertThat(weekly(run, 3).getGroups()).singleElement().satisfies(g -> {
            assertThat(g.setsBefore()).isEqualTo(9);
            assertThat(g.setsAfter()).isEqualTo(10);
        });
        assertThat(ledger(run, "back")).isEqualTo(10);
        assertThat(weekly(run, 3).getPlanAfter()).hasSize(6);
    }

    @Test
    void aWorkoutThatComesTwiceStillGrows() {
        MesocycleEntity run = run(3, "back", "grow");
        Workout twice = new Workout(run, "A1 A5 B3", "Evezés", "back", 3);
        twice.done(run, 2);

        workoutService.getToday(owner, null);

        assertThat(twice.sets(0)).containsExactly(4, 4, 4);
        assertThat(change(run, "back")).isEqualTo("+2 (6 → 8)");
    }

    @Test
    void aWorkoutOfOneWeekIsJudgedByTheLastTimeItCame() {
        MesocycleEntity run = run(3, "back", "grow", "chest", "grow");
        Workout rowA = new Workout(run, "A1", "Evezés", "back", 3);
        Workout rowB = new Workout(run, "B1", "Húzódzkodás", "back", 3);
        Workout pressA = new Workout(run, "A2", "Fekvenyomás", "chest", 3);
        Workout pressB = new Workout(run, "B2", "Tolódzkodás", "chest", 3);
        rowA.done(run, 1);      // back: week A done, week B missed
        pressB.done(run, 2);    // chest: the other way round

        workoutService.getToday(owner, null);

        assertThat(rowA.sets(0)).containsExactly(4);
        assertThat(rowB.sets(0)).containsExactly(3);
        assertThat(pressA.sets(0)).containsExactly(3);
        assertThat(pressB.sets(0)).containsExactly(3);
        assertThat(reasons(run, 3, "chest")).contains("sets_missed");
    }

    @Test
    void onlyTheMusclesOfTheComingWeekAreDecided() {
        MesocycleEntity run = run(4, "back", "grow", "chest", "grow");
        Workout back = new Workout(run, "A1", "Evezés", "back", 3);
        Workout chest = new Workout(run, "B1", "Fekvenyomás", "chest", 3);
        chest.done(run, 2);
        back.done(run, 3);

        workoutService.getToday(owner, null);

        assertThat(weekly(run, 4).getGroups()).extracting(WeekProposalGroupJson::muscle).containsExactly("chest");
        assertThat(chest.sets(0)).containsExactly(4);
        assertThat(ledger(run, "back")).isZero();       // not trained this week, still in the ledger
        assertThat(ledger(run, "chest")).isEqualTo(4);
    }

    // ── the ceiling and the reductions ───────────────────────────────────────────────────────────

    @Test
    void theHeavierWeekKeepsTheCeiling() {
        MesocycleEntity run = run(3, "chest", "grow"); // 8–14
        Workout press = new Workout(run, "A1 B1 B4", "Fekvenyomás", "chest", 4, "Tárogatás", "chest", 3);
        press.done(run, 2);

        workoutService.getToday(owner, null);

        assertThat(press.sets(0)).containsExactly(4, 4, 4);
        assertThat(press.sets(1)).containsExactly(3, 3, 3);
        assertThat(reasons(run, 3, "chest")).containsExactly("at_ceiling");
    }

    @Test
    void aWeekThatWasTooMuchAtTheTopTakesASetOffInTheNextOne() {
        MesocycleEntity run = run(4, "chest", "grow");
        Workout press = new Workout(run, "A1 A4 B1", "Fekvenyomás", "chest", 4, "Tárogatás", "chest", 3);
        WorkoutSessionEntity last = press.done(run, 3).get(1);
        train.createFeedback(owner, last.getId(), press.rows.get(1).get(0).getId(), 3, 1, 3);

        workoutService.getToday(owner, null);

        assertThat(press.sets(0)).containsExactly(3, 3, 3);
        assertThat(press.sets(1)).containsExactly(3, 3, 3);
        assertThat(reasons(run, 4, "chest")).containsExactly("too_much");
    }

    // ── a muscle of one of the two weeks: its last time was two weeks ago ────────────────────────

    @Test
    void aMuscleOfOneWeekIsHeldByThePainOfItsOwnLastTime() {
        MesocycleEntity run = run(5, "chest", "grow", "back", "grow");
        Workout press = new Workout(run, "A1 A4", "Fekvenyomás", "chest", 4);
        Workout row = new Workout(run, "B1 B4", "Evezés", "back", 4);
        WorkoutSessionEntity last = press.done(run, 3).get(1);
        row.done(run, 4);
        train.createFeedback(owner, last.getId(), press.rows.get(1).get(0).getId(), 3, 2, 2);

        workoutService.getToday(owner, null);

        assertThat(press.sets(0)).containsExactly(4, 4);
        assertThat(reasons(run, 5, "chest")).containsExactly("joint_pain");
    }

    @Test
    void aMuscleOfBothWeeksListensToLastWeekOnly() {
        MesocycleEntity run = run(5, "chest", "grow");
        Workout press = new Workout(run, "A1 B4", "Fekvenyomás", "chest", 3);
        WorkoutSessionEntity before = press.done(run, 3).get(0);
        press.done(run, 4);
        train.createFeedback(owner, before.getId(), press.rows.get(0).get(0).getId(), 3, 2, 2);

        workoutService.getToday(owner, null);

        assertThat(press.sets(0)).containsExactly(4, 4);
    }

    @Test
    void aMuscleOfOneWeekThatWasTooMuchAtTheTopLosesASetTheNextTimeItComes() {
        MesocycleEntity run = run(5, "chest", "grow", "back", "grow");
        Workout press = new Workout(run, "A1 A4", "Fekvenyomás", "chest", 4, "Tárogatás", "chest", 3);
        Workout row = new Workout(run, "B1 B4", "Evezés", "back", 4);
        WorkoutSessionEntity last = press.done(run, 3).get(1);
        row.done(run, 4);
        train.createFeedback(owner, last.getId(), press.rows.get(1).get(0).getId(), 3, 1, 3);

        workoutService.getToday(owner, null);

        assertThat(press.sets(0)).containsExactly(3, 3);
        assertThat(press.sets(1)).containsExactly(3, 3);
        assertThat(reasons(run, 5, "chest")).containsExactly("too_much");
    }

    // ── the light week ───────────────────────────────────────────────────────────────────────────

    @Test
    void theLightWeekHalvesTheDaysOfWeekA() {
        MesocycleEntity run = run(7, "back", "grow", "chest", "grow");
        Workout shared = new Workout(run, "A1 A5 B3", "Evezés", "back", 4);
        Workout onlyB = new Workout(run, "B1", "Fekvenyomás", "chest", 4);
        shared.done(run, 6);
        onlyB.done(run, 6);

        workoutService.getToday(owner, null);

        assertThat(shared.sets(0)).containsExactly(2, 2, 2);
        assertThat(onlyB.sets(0)).containsExactly(4);
        assertThat(change(run, "back")).isEqualTo("Deload 8 → 4");
        assertThat(setLines(weekly(run, 7))).singleElement().satisfies(l -> assertThat(l.reasons()).containsExactly("deload"));
        assertThat(ledger(run, "back")).isEqualTo(4);
        assertThat(ledger(run, "chest")).isZero();
    }

    // ── manual review ────────────────────────────────────────────────────────────────────────────

    @Test
    void aWaitingReviewStillTurnsTheWeek() {
        MesocycleEntity run = run(3, "back", "grow");
        run.setWeeklyReviewMode("manual");
        mesocycleRepository.saveAndFlush(run);
        Workout a = new Workout(run, "A1 A5 B3", "Evezés", "back", 3);
        a.done(run, 2);

        workoutService.getToday(owner, null);

        MesoWeekProposalEntity p = weekly(run, 3);
        assertThat(p.getStatus()).isEqualTo(MesoWeekProposalEntity.STATUS_PENDING);
        assertThat(a.sets(0)).containsExactly(3, 3, 3);
        assertThat(ledger(run, "back")).isEqualTo(6);

        proposals.applySetLine(p, setLines(p).get(0));
        assertThat(a.sets(0)).containsExactly(4, 4, 4);
    }

    // ── planned beside done ──────────────────────────────────────────────────────────────────────

    @Test
    void everyWeekOfTheArcCountsItsOwnWorkouts() {
        MesocycleEntity run = run(2, "back", "grow", "chest", "grow");
        new Workout(run, "A1 A5 B3", "Evezés", "back", 3);
        new Workout(run, "B1", "Fekvenyomás", "chest", 4);

        workoutService.getToday(owner, null);

        Map<String, int[]> planned = arcs.plannedPath(owner, mesocycleRepository.findById(run.getId()).orElseThrow(), 2);
        // back: A 6, B 3 as they are, then +1 a week on every day up to five sets · light week: A halved
        assertThat(planned.get("back")).containsExactly(6, 3, 8, 5, 10, 5, 6);
        assertThat(planned.get("chest")).containsExactly(0, 4, 0, 5, 0, 5, 0);
    }

    @Test
    void aPastWeekShowsWhatItPrescribed() {
        MesocycleEntity run = run(3, "back", "grow");
        Workout a = new Workout(run, "A1 A5 B3", "Evezés", "back", 3);
        a.done(run, 1);
        a.done(run, 2);
        workoutService.getToday(owner, null);   // week 3: 3 → 4

        assertThat(arcs.plannedPath(owner, mesocycleRepository.findById(run.getId()).orElseThrow(), 3).get("back"))
            .startsWith(6, 3, 8);
    }

    // ── a priority he changes ────────────────────────────────────────────────────────────────────

    /** Week 3 is an A week with 9 sets of back; the raise is of that week, and both weeks stay within the new band. */
    @Test
    void aRaisedPriorityLiftsTheRunningWeeksWorkouts() {
        MesocycleEntity run = run(3);
        Workout twice = new Workout(run, "A1 A5 B3", "Evezés", "back-mid", 3);
        Workout once = new Workout(run, "A3 B1 B5", "Húzódzkodás", "back-wide", 3);
        Workout onlyB = new Workout(run, "B6", "Lehúzás", "back-wide", 3);

        trainService.updateMusclePriorities(owner, run.getId(), Map.of("back", "emphasize"), null);

        int a = twice.sets(0).get(0);
        int b = once.sets(0).get(0);
        assertThat(2 * a + b).isBetween(14, 22);
        assertThat(a + 2 * b + 3).isBetween(14, 22);
        assertThat(twice.sets(0)).containsOnly(a);
        assertThat(once.sets(0)).containsOnly(b);
        assertThat(onlyB.sets(0)).containsExactly(3);
        MesoWeekProposalEntity change = proposalRepository.findAll().stream()
            .filter(p -> run.getId().equals(p.getMesocycleId())).findFirst().orElseThrow();
        assertThat(change.getKind()).isEqualTo(MesoWeekProposalEntity.KIND_TIER_CHANGE);
        assertThat(change.getLines()).extracting(WeekProposalLineJson::exerciseName).doesNotHaveDuplicates()
            .isSubsetOf("Evezés", "Húzódzkodás");
        assertThat(change.getGroups()).singleElement().satisfies(g -> {
            assertThat(g.setsBefore()).isEqualTo(9);
            assertThat(g.setsAfter()).isEqualTo(2 * a + b);
        });
        assertThat(volumeRepo.findByCreatedByAndMesocycleIdInOrderByMuscleAsc(owner, List.of(run.getId())))
            .filteredOn(r -> "back".equals(r.getMuscle())).singleElement()
            .satisfies(r -> assertThat(r.getSource().adjustments()).last()
                .satisfies(x -> assertThat(x.label()).isEqualTo("prioritás-váltás: 9 → " + (2 * a + b))));
    }

    // ── helpers ──────────────────────────────────────────────────────────────────────────────────

    private static List<WeekProposalLineJson> setLines(MesoWeekProposalEntity p) {
        return p.getLines().stream().filter(l -> WeekProposalLineJson.KIND_SETS.equals(l.kind())).toList();
    }

    private MesoWeekProposalEntity weekly(MesocycleEntity run, int week) {
        return proposalRepository.findWeekly(owner, run.getId(), week).orElseThrow();
    }

    private List<String> reasons(MesocycleEntity run, int week, String group) {
        return weekly(run, week).getGroups().stream().filter(g -> group.equals(g.muscle())).findFirst().orElseThrow()
            .reasons();
    }

    private String change(MesocycleEntity run, String group) {
        return mesocycleRepository.findById(run.getId()).orElseThrow().getVolumeRecompute().changes().stream()
            .filter(c -> group.equals(c.muscle())).findFirst().orElseThrow().change();
    }

    private Integer ledger(MesocycleEntity run, String group) {
        return volumeRepo.findByCreatedByAndMesocycleIdInOrderByMuscleAsc(owner, List.of(run.getId())).stream()
            .filter(r -> group.equals(r.getMuscle())).map(MuscleGroupVolumeLogEntity::getCurrentSets).findFirst().orElseThrow();
    }
}
