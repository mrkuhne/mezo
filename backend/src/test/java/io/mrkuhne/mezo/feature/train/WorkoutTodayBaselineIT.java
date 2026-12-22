package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.ExerciseSetResponse;
import io.mrkuhne.mezo.api.dto.LastWeekRef;
import io.mrkuhne.mezo.api.dto.PrescribedSet;
import io.mrkuhne.mezo.api.dto.RecordBaseline;
import io.mrkuhne.mezo.api.dto.RecordBaselineDay;
import io.mrkuhne.mezo.api.dto.RecordSetRef;
import io.mrkuhne.mezo.api.dto.TodayExercise;
import io.mrkuhne.mezo.api.dto.WorkoutAsPlannedRequest;
import io.mrkuhne.mezo.api.dto.WorkoutExerciseChangeRequest;
import io.mrkuhne.mezo.api.dto.WorkoutExerciseChangeRequest.ScopeEnum;
import io.mrkuhne.mezo.api.dto.WorkoutExerciseChangeResponse;
import io.mrkuhne.mezo.api.dto.WorkoutInstanceResponse;
import io.mrkuhne.mezo.api.dto.WorkoutTodayResponse;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.TestPropertySource;

/**
 * Today's workout per template day (mezo-r36n9.235.1, spec §5.3, §5.4 and §5.6): the record baseline, last
 * time and the recommended weight of each exercise follow the day being trained.
 */
class WorkoutTodayBaselineIT extends ApiIntegrationTest {

    private static final String PULL = "Evezés";
    private static final String SWAP = "Lehúzás";
    private static final String FIRST_ON_DAY =
        "Ezen a napon most csinálod először, ezért a közös előzményedből indulunk.";
    private static final String DAY_STALE =
        "Ezen a napon rég csináltad, ezért a frissebb edzésedből indulunk.";

    @Autowired private TrainPopulator train;
    @Autowired private RecoveryPeriodPopulator recovery;
    @Autowired private WorkoutService workoutService;

    private RegisteredUser user;
    private UUID block;
    private WorkoutSessionEntity monday;
    private WorkoutSessionEntity thursday;
    private ExerciseEntity mondayRow;
    private ExerciseEntity thursdayRow;

    @BeforeEach
    void setUp() {
        user = registerUser("baseline");
        block = train.createActiveMeso(user.id()).getId();
        monday = day("Hét", 0);
        thursday = day("Csü", 2);
        mondayRow = train.createExercise(user.id(), monday.getId(), PULL, 0);
        thursdayRow = train.createExercise(user.id(), thursday.getId(), PULL, 0);
    }

    private WorkoutSessionEntity day(String label, int order) {
        return train.createWorkoutSession(user.id(), block, label, "gym", order, "active");
    }

    private static LocalDate ago(int days) {
        return LocalDate.now().minusDays(days);
    }

    private WorkoutSessionEntity instance(WorkoutSessionEntity day, int daysAgo) {
        return train.createWorkoutInstance(user.id(), day, ago(daysAgo), "completed");
    }

    /** A completed instance of {@code day} with one full working set (RIR 1) on {@code ex}. */
    private WorkoutSessionEntity done(WorkoutSessionEntity day, ExerciseEntity ex, int daysAgo, String kg, int reps) {
        WorkoutSessionEntity instance = instance(day, daysAgo);
        train.createLoggedSet(user.id(), ex.getId(), instance.getId(), 0, kg, reps, 1);
        return instance;
    }

    private WorkoutSessionEntity running(WorkoutSessionEntity day) {
        return train.createWorkoutInstance(user.id(), day, LocalDate.now(), "active");
    }

    private WorkoutTodayResponse today(WorkoutSessionEntity day) {
        return getForBody("/api/train/workouts/today?templateSessionId=" + day.getId(), user.headers(),
            HttpStatus.OK, WorkoutTodayResponse.class);
    }

    private TodayExercise pull(WorkoutSessionEntity day) {
        return named(today(day), PULL);
    }

    private WorkoutExerciseChangeResponse swapForToday(WorkoutSessionEntity running, ExerciseEntity replaced,
                                                       UUID catalogId) {
        return postForBody("/api/train/workouts/" + running.getId() + "/exercises",
            WorkoutExerciseChangeRequest.builder()
                .catalogId(catalogId).name(SWAP).muscle("back").type(WorkoutExerciseChangeRequest.TypeEnum.COMPOUND)
                .warmupSets(1).workingSets(3).repMin(6).repMax(8).targetRIR(1)
                .scope(ScopeEnum.TODAY).replacesExerciseId(replaced.getId()).build(),
            user.headers(), HttpStatus.OK, WorkoutExerciseChangeResponse.class);
    }

    private static TodayExercise named(WorkoutTodayResponse r, String name) {
        return r.getExercises().stream().filter(e -> name.equals(e.getName())).findFirst().orElseThrow();
    }

    private static RecordBaselineDay current(RecordBaseline b) {
        assertThat(b).isNotNull();
        List<RecordBaselineDay> current = b.getDays().stream().filter(RecordBaselineDay::getIsCurrent).toList();
        assertThat(current).hasSize(1);
        return current.get(0);
    }

    private static void assertBest(RecordSetRef best, String kg, int reps, LocalDate date) {
        assertThat(best.getWeightKg()).isEqualByComparingTo(kg);
        assertThat(best.getReps()).isEqualTo(reps);
        assertThat(best.getDate()).isEqualTo(date);
    }

    private static void assertLast(LastWeekRef last, String kg, int reps, LocalDate date) {
        assertThat(last.getWeightKg()).isEqualByComparingTo(kg);
        assertThat(last.getReps()).isEqualTo(reps);
        assertThat(last.getRir()).isEqualTo(1);
        assertThat(last.getDate()).isEqualTo(date);
    }

    private static void assertSource(TodayExercise e, String scope, String source) {
        assertThat(e.getRecordBaseline()).isNotNull();
        assertThat(e.getRecordBaseline().getScope()).isEqualTo(scope);
        assertThat(e.getRecordBaseline().getSource()).isEqualTo(source);
    }

    private static BigDecimal workingKg(TodayExercise e) {
        return e.getPrescribedSets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING)
            .findFirst().orElseThrow().getTargetWeightKg();
    }

    @Test
    void baselineIsAlwaysSent() {
        WorkoutTodayResponse noHistory = today(monday);
        assertThat(noHistory.getExercises()).isNotEmpty()
            .allSatisfy(e -> assertThat(e.getRecordBaseline()).isNotNull());
        TodayExercise first = named(noHistory, PULL);
        assertSource(first, "DAY", "FIRST_ON_DAY");
        assertThat(first.getRecordBaseline().getAllTimeBest()).isNull();
        assertThat(first.getRecordBaseline().getDays()).hasSize(2).allSatisfy(d -> assertThat(d.getBest()).isNull());
        assertThat(first.getLastWeek()).isNull();

        WorkoutSessionEntity custom = train.createCustomTemplateDay(user.id(), "Saját");
        train.createExercise(user.id(), custom.getId(), PULL, 0);
        TodayExercise own = pull(custom);
        assertSource(own, "SHARED", "SHARED");
        assertThat(own.getRecordBaseline().getDays()).isEmpty();
    }

    @Test
    void daysAreInBlockOrderAndOnlyOneIsCurrent() {
        WorkoutSessionEntity tuesday = day("Kedd", 1); // created last, second in the block
        train.createExercise(user.id(), tuesday.getId(), PULL, 0);
        done(monday, mondayRow, 9, "85", 5);
        done(thursday, thursdayRow, 6, "70", 8);

        RecordBaseline b = pull(thursday).getRecordBaseline();

        assertThat(b).isNotNull();
        assertThat(b.getDays()).extracting(RecordBaselineDay::getTemplateSessionId)
            .containsExactly(monday.getId(), tuesday.getId(), thursday.getId());
        assertThat(b.getDays()).extracting(RecordBaselineDay::getDayLabel).containsExactly("Hét", "Kedd", "Csü");
        assertThat(b.getDays()).extracting(RecordBaselineDay::getIsCurrent).containsExactly(false, false, true);
        assertBest(b.getDays().get(0).getBest(), "85", 5, ago(9));
        assertThat(b.getDays().get(1).getBest()).isNull();
        assertBest(b.getDays().get(2).getBest(), "70", 8, ago(6));
        assertBest(b.getAllTimeBest(), "85", 5, ago(9));
    }

    @Test
    void sharedHasNoDays() {
        ExerciseEntity once = train.createExercise(user.id(), monday.getId(), SWAP, 1);
        done(monday, once, 7, "60", 8);

        TodayExercise e = named(today(monday), SWAP);

        assertSource(e, "SHARED", "SHARED");
        assertThat(e.getRecordBaseline().getDays()).isEmpty();
        assertBest(e.getRecordBaseline().getAllTimeBest(), "60", 8, ago(7));
    }

    @Test
    void labelIsTheTemplateDays() {
        done(monday, mondayRow, 7, "80", 8);
        WorkoutSessionEntity moved = running(monday);
        moved.setDayLabel("Szo"); // Monday's workout, done on Saturday
        train.save(moved);

        RecordBaselineDay day = current(pull(monday).getRecordBaseline());

        assertThat(day.getTemplateSessionId()).isEqualTo(monday.getId());
        assertThat(day.getDayLabel()).isEqualTo("Hét");
        assertBest(day.getBest(), "80", 8, ago(7));
    }

    @ParameterizedTest
    @ValueSource(strings = {"SHARED", "DAY", "FIRST_ON_DAY", "DAY_STALE"})
    void lastTimeFollowsTheSource(String source) {
        switch (source) {
            case "SHARED" -> {
                ExerciseEntity once = train.createExercise(user.id(), monday.getId(), SWAP, 1);
                done(monday, once, 9, "60", 8);
                WorkoutSessionEntity custom = train.createCustomTemplateDay(user.id(), "Saját");
                done(custom, train.createExercise(user.id(), custom.getId(), SWAP, 0), 2, "50", 8);

                TodayExercise e = named(today(monday), SWAP);
                assertSource(e, "SHARED", "SHARED");
                assertLast(e.getLastWeek(), "50", 8, ago(2));
            }
            case "DAY" -> {
                WorkoutSessionEntity own = done(monday, mondayRow, 9, "75", 8);
                train.createLoggedSet(user.id(), mondayRow.getId(), own.getId(), 1, "80", 7, 1);
                train.createExerciseSetFull(user.id(), mondayRow.getId(), own.getId(), 2, // no RIR: not a top set
                    new BigDecimal("90"), 3, false);
                done(thursday, thursdayRow, 2, "50", 8);

                TodayExercise e = pull(monday);
                assertSource(e, "DAY", "DAY");
                assertLast(e.getLastWeek(), "80", 7, ago(9));
            }
            case "FIRST_ON_DAY" -> {
                done(thursday, thursdayRow, 2, "70", 8); // at the top of 6–8: ready for a step up

                TodayExercise e = pull(monday);
                assertSource(e, "DAY", "FIRST_ON_DAY");
                assertLast(e.getLastWeek(), "70", 8, ago(2));
                assertThat(e.getRationale()).isEqualTo(FIRST_ON_DAY);
                assertThat(workingKg(e)).isEqualByComparingTo("70");
                assertThat(current(e.getRecordBaseline()).getBest()).isNull();
            }
            default -> {
                done(monday, mondayRow, 40, "90", 8);
                done(thursday, thursdayRow, 5, "70", 8);

                TodayExercise e = pull(monday);
                assertSource(e, "DAY", "DAY_STALE");
                assertLast(e.getLastWeek(), "70", 8, ago(5));
                assertThat(e.getRationale()).isEqualTo(DAY_STALE);
                assertThat(workingKg(e)).isEqualByComparingTo("70");
                assertBest(current(e.getRecordBaseline()).getBest(), "90", 8, ago(40)); // the record has no age limit
            }
        }
    }

    /** A gentle comeback day prescribes through its own branch, so it has to read the day too. */
    @Test
    void comebackReadsTheDaysHistory() {
        done(monday, mondayRow, 20, "100", 8);
        done(thursday, thursdayRow, 18, "60", 8);
        recovery.ended(user.id(), Reason.ILLNESS, ago(4), LocalDate.now());

        WorkoutTodayResponse r = today(monday);

        assertThat(r.getComeback()).isNotNull();
        // 100 × 0.9 from Monday's own set; Thursday's newer 60 would give 55
        assertThat(workingKg(named(r, PULL))).isEqualByComparingTo("90");
    }

    @Test
    void lastTimeIsEmptyWhenTheNewestHasNoFullSet() {
        done(monday, mondayRow, 14, "80", 8);
        WorkoutSessionEntity newest = instance(monday, 7);
        train.createExerciseSetFull(user.id(), mondayRow.getId(), newest.getId(), 0, // no RIR
            new BigDecimal("82.5"), 8, false);
        done(thursday, thursdayRow, 3, "70", 8);

        TodayExercise e = pull(monday);

        assertSource(e, "DAY", "DAY");
        assertThat(e.getLastWeek()).isNull();
        assertBest(current(e.getRecordBaseline()).getBest(), "82.5", 8, ago(7)); // a record needs no RIR
    }

    @Test
    void refreshMidWorkoutDoesNotRaiseTheBar() {
        done(monday, mondayRow, 7, "80", 8);
        done(thursday, thursdayRow, 4, "85", 8);
        WorkoutSessionEntity open = running(monday);
        train.createLoggedSet(user.id(), mondayRow.getId(), open.getId(), 0, "100", 8, 1);

        TodayExercise e = pull(monday);

        assertBest(current(e.getRecordBaseline()).getBest(), "80", 8, ago(7));
        assertBest(e.getRecordBaseline().getAllTimeBest(), "85", 8, ago(4));
        assertLast(e.getLastWeek(), "80", 8, ago(7));
    }

    @Test
    void swapResponseCarriesTheBaseline() {
        ExerciseEntity onThursday = train.createExercise(user.id(), thursday.getId(), SWAP, 1);
        done(thursday, onThursday, 3, "70", 8);
        WorkoutSessionEntity earlier = instance(monday, 10); // swapped in for one Monday before
        ExerciseEntity swappedIn = train.createExercise(user.id(), earlier.getId(), SWAP, 0);
        train.createLoggedSet(user.id(), swappedIn.getId(), earlier.getId(), 0, "50", 8, 1);

        WorkoutExerciseChangeResponse res = swapForToday(running(monday), mondayRow, null);

        TodayExercise e = named(res.getToday(), SWAP);
        assertThat(e.getId()).isEqualTo(res.getExerciseId());
        // the swapped row belongs to the running workout, its history to the Monday template day
        assertSource(e, "DAY", "DAY");
        RecordBaselineDay day = current(e.getRecordBaseline());
        assertThat(day.getTemplateSessionId()).isEqualTo(monday.getId());
        assertBest(day.getBest(), "50", 8, ago(10));
        assertBest(e.getRecordBaseline().getAllTimeBest(), "70", 8, ago(3));
        assertLast(e.getLastWeek(), "50", 8, ago(10));
    }

    @Test
    void bookedAsPlannedUsesTheDay() {
        done(monday, mondayRow, 16, "40", 8);
        done(thursday, thursdayRow, 15, "100", 8);
        BigDecimal planned = workingKg(pull(monday));
        assertThat(planned).isBetween(new BigDecimal("40"), new BigDecimal("50")); // Monday's own, not Thursday's

        WorkoutInstanceResponse booked = workoutService.completeAsPlanned(user.id(), WorkoutAsPlannedRequest.builder()
            .templateSessionId(monday.getId()).date(ago(1))
            .startedAt(ago(1).atTime(18, 0).atZone(ZoneId.of("Europe/Budapest")).toOffsetDateTime())
            .clientRef(UUID.randomUUID()).overrides(List.of()).build());

        assertThat(booked.getSets().stream()
            .filter(s -> s.getExerciseId().equals(mondayRow.getId())
                && s.getKind() == ExerciseSetResponse.KindEnum.WORKING))
            .isNotEmpty().allSatisfy(s -> assertThat(s.getWeightKg()).isEqualByComparingTo(planned));
    }

    @Test
    void catalogIdForLinkedUnlinkedSwappedAndRunning() {
        UUID linkedTo = train.createUserCatalogExercise(user.id(), "Mellgép", "chest-mid", "compound").getId();
        UUID swappedTo = train.createUserCatalogExercise(user.id(), SWAP, "back-mid", "compound").getId();
        train.createExercise(user.id(), monday.getId(), "Mellgép", 1, "chest", "compound", linkedTo);

        WorkoutTodayResponse planned = today(monday);
        assertThat(named(planned, "Mellgép").getCatalogId()).isEqualTo(linkedTo);
        assertThat(named(planned, PULL).getCatalogId()).isNull();

        WorkoutSessionEntity open = running(monday);
        assertThat(named(today(monday), "Mellgép").getCatalogId()).isEqualTo(linkedTo);

        WorkoutTodayResponse swapped = swapForToday(open, mondayRow, swappedTo).getToday();
        assertThat(named(swapped, SWAP).getCatalogId()).isEqualTo(swappedTo);
        assertThat(named(today(monday), SWAP).getCatalogId()).isEqualTo(swappedTo);
    }

    /** The baseline and last time don't depend on the recommendation engine (the gate is fixed per context). */
    @Nested
    @TestPropertySource(properties = "mezo.feature.hypertrophy-drive.enabled=false")
    class EngineOff extends ApiIntegrationTest {

        @Autowired private WorkoutService service;
        @Autowired private TrainPopulator populator;
        @Autowired private DatabasePopulator databasePopulator;

        @Test
        void baselineIsAlwaysSent() {
            UUID owner = databasePopulator.populateUser("baseline-off@test.local");
            UUID meso = populator.createActiveMeso(owner).getId();
            WorkoutSessionEntity mon = populator.createWorkoutSession(owner, meso, "Hét", "gym", 0, "active");
            WorkoutSessionEntity thu = populator.createWorkoutSession(owner, meso, "Csü", "gym", 1, "active");
            populator.createExercise(owner, mon.getId(), PULL, 0);
            ExerciseEntity onThursday = populator.createExercise(owner, thu.getId(), PULL, 0);
            WorkoutSessionEntity last = populator.createWorkoutInstance(owner, thu, ago(3), "completed");
            populator.createLoggedSet(owner, onThursday.getId(), last.getId(), 0, "70", 8, 1);

            TodayExercise e = named(service.getToday(owner, mon.getId()), PULL);

            assertThat(e.getPrescribedSets()).isNullOrEmpty(); // the engine really is off
            assertSource(e, "DAY", "FIRST_ON_DAY");
            assertBest(e.getRecordBaseline().getAllTimeBest(), "70", 8, ago(3));
            assertLast(e.getLastWeek(), "70", 8, ago(3));
        }
    }
}
