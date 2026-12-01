package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.within;

import io.mrkuhne.mezo.api.dto.ExerciseSetResponse;
import io.mrkuhne.mezo.api.dto.SetLegInput;
import io.mrkuhne.mezo.api.dto.SetLegKind;
import io.mrkuhne.mezo.api.dto.SetLogRequest;
import io.mrkuhne.mezo.api.dto.SetUpdateRequest;
import io.mrkuhne.mezo.api.dto.SportSessionCreateRequest;
import io.mrkuhne.mezo.api.dto.SportSessionResponse;
import io.mrkuhne.mezo.api.dto.Technique;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.service.SportService;
import io.mrkuhne.mezo.feature.train.service.SportSessionLoggedEvent;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.function.Supplier;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.event.ApplicationEvents;
import org.springframework.test.context.event.RecordApplicationEvents;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * A save whose answer was lost is sent again by the phone's outbox with the same {@code clientRef}
 * (mezo-r36n9.248 workout sets, mezo-r36n9.216 sport sessions): the repeat returns the first row and stores nothing.
 * Values are never compared, so two equal real sets are both kept. Not class-transactional: the race needs
 * separately committing transactions.
 */
@RecordApplicationEvents
class TrainClientRefIT extends AbstractIntegrationTest {

    @Autowired private WorkoutService workouts;
    @Autowired private SportService sport;
    @Autowired private TrainPopulator train;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private PlatformTransactionManager transactionManager;
    @Autowired private ApplicationEvents events;

    private record Gym(UUID owner, UUID workout, UUID exercise) {}

    private Gym gym(String email) {
        return gym(databasePopulator.populateUser(email));
    }

    private Gym gym(UUID owner) {
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        WorkoutSessionEntity instance = train.startInstance(owner, day.getId());
        return new Gym(owner, instance.getId(), ex.getId());
    }

    private static SetLogRequest set(Gym g, UUID ref) {
        return SetLogRequest.builder().exerciseId(g.exercise()).setIndex(0)
            .weightKg(new BigDecimal("80")).reps(8).rir(1).clientRef(ref).build();
    }

    private static SetLogRequest dropSet(Gym g, UUID ref) {
        SetLogRequest r = set(g, ref);
        r.setTechnique(Technique.DROP);
        r.setLegs(List.of(leg("60", 8), leg("45", 6)));
        return r;
    }

    private static SetLegInput leg(String weight, int reps) {
        return SetLegInput.builder().kind(SetLegKind.DROP).weightKg(new BigDecimal(weight)).reps(reps).restSec(15).build();
    }

    private ExerciseSetResponse log(Gym g, SetLogRequest r) {
        return workouts.logSet(g.owner(), g.workout(), r);
    }

    private static SportSessionCreateRequest bike(UUID ref) {
        return SportSessionCreateRequest.builder().sport("bike").date(LocalDate.now()).time("10:00")
            .duration(45).rpe(new BigDecimal("6")).clientRef(ref).build();
    }

    /** Every stored row, the deleted ones too. */
    private long rows(String table, UUID owner) {
        return jdbc.queryForObject("select count(*) from " + table + " where created_by = ?", Long.class, owner);
    }

    private long liveRows(String table, UUID owner) {
        return jdbc.queryForObject("select count(*) from " + table + " where created_by = ? and is_deleted = false",
            Long.class, owner);
    }

    private long legs(UUID owner) {
        return jdbc.queryForObject("select count(*) from exercise_set_leg l join exercise_set s"
            + " on s.id = l.exercise_set_id where s.created_by = ?", Long.class, owner);
    }

    // --- sets

    @Test
    void testLogSet_shouldReturnTheFirstSet_whenTheSameRefIsSentAgain() {
        Gym g = gym("ref-set@test.local");
        UUID ref = UUID.randomUUID();

        ExerciseSetResponse first = log(g, dropSet(g, ref));
        ExerciseSetResponse again = log(g, dropSet(g, ref));

        assertThat(again.getId()).isEqualTo(first.getId());
        assertThat(again.getTechnique()).isEqualTo(Technique.DROP);
        assertThat(again.getLegs()).hasSize(2);
        assertThat(again.getWeightKg()).isEqualByComparingTo("80");
        assertThat(rows("exercise_set", g.owner())).isEqualTo(1);
        assertThat(legs(g.owner())).isEqualTo(2);
    }

    @Test
    void testLogSet_shouldStoreEveryField_whenARefIsSent() {
        Gym g = gym("ref-set-fields@test.local");
        SetLogRequest withRef = set(g, UUID.randomUUID());
        SetLogRequest without = set(g, null);
        for (SetLogRequest r : List.of(withRef, without)) {
            r.setSide("L");
            r.setNote("megjegyzés");
            r.setTargetWeightKg(new BigDecimal("82.5"));
            r.setTargetReps(9);
        }

        ExerciseSetResponse a = log(g, withRef);
        ExerciseSetResponse b = log(g, without);

        assertThat(a).usingRecursiveComparison().ignoringFields("id", "doneAt", "medals")
            .withComparatorForType(BigDecimal::compareTo, BigDecimal.class).isEqualTo(b);
        assertThat(jdbc.queryForObject("select count(*) from exercise_set where created_by = ? and done_at is not null"
            + " and target_rep_min is not null and target_rep_max is not null and kind = 'working'"
            + " and target_reps = 9 and workout_session_id = ?", Long.class, g.owner(), g.workout())).isEqualTo(2);
    }

    @Test
    void testLogSet_shouldKeepBoth_whenTwoEqualRealSetsHaveTheirOwnRefs() {
        Gym g = gym("ref-equal@test.local");

        ExerciseSetResponse first = log(g, set(g, UUID.randomUUID()));
        ExerciseSetResponse second = log(g, set(g, UUID.randomUUID()));

        assertThat(second.getId()).isNotEqualTo(first.getId());
        assertThat(liveRows("exercise_set", g.owner())).isEqualTo(2);
    }

    @Test
    void testLogSet_shouldStillStoreEverySet_whenNoRefIsSent() {
        Gym g = gym("ref-none@test.local");

        log(g, set(g, null));
        log(g, set(g, null));

        assertThat(liveRows("exercise_set", g.owner())).isEqualTo(2);
    }

    @Test
    void testLogSet_shouldAnswerARepeatButRefuseANewSet_whenTheWorkoutIsFinished() {
        Gym g = gym("ref-finished@test.local");
        UUID ref = UUID.randomUUID();
        ExerciseSetResponse first = log(g, set(g, ref));
        workouts.finishWorkout(g.owner(), g.workout(), null);

        assertThat(log(g, set(g, ref)).getId()).isEqualTo(first.getId());

        assertThatThrownBy(() -> log(g, set(g, UUID.randomUUID())))
            .isInstanceOfSatisfying(SystemRuntimeErrorException.class,
                ex -> assertThat(ex.getStatus()).isEqualTo(HttpStatus.CONFLICT));
        assertThat(rows("exercise_set", g.owner())).isEqualTo(1);
    }

    @Test
    void testLogSet_shouldNotBringASetBack_whenItWasDeletedBeforeTheRepeat() {
        Gym g = gym("ref-deleted@test.local");
        UUID ref = UUID.randomUUID();
        ExerciseSetResponse first = log(g, set(g, ref));
        workouts.deleteSet(g.owner(), g.workout(), first.getId());

        assertThat(log(g, set(g, ref)).getId()).isEqualTo(first.getId());

        assertThat(liveRows("exercise_set", g.owner())).isZero();
        assertThat(rows("exercise_set", g.owner())).isEqualTo(1);
    }

    @Test
    void testLogSet_shouldKeepTheCorrection_whenTheSetWasEditedBeforeTheRepeat() {
        Gym g = gym("ref-edited@test.local");
        UUID ref = UUID.randomUUID();
        ExerciseSetResponse first = log(g, set(g, ref));
        workouts.updateSet(g.owner(), g.workout(), first.getId(),
            SetUpdateRequest.builder().weightKg(new BigDecimal("85")).reps(6).rir(0).build());

        ExerciseSetResponse again = log(g, set(g, ref));

        assertThat(again.getId()).isEqualTo(first.getId());
        assertThat(again.getWeightKg()).isEqualByComparingTo("85");
        assertThat(again.getReps()).isEqualTo(6);
        assertThat(jdbc.queryForObject("select reps from exercise_set where id = ?", Integer.class, first.getId()))
            .isEqualTo(6);
        assertThat(rows("exercise_set", g.owner())).isEqualTo(1);
    }

    /** After a relaunch the phone resolves the workout id again, so the repeat can be addressed to another one. */
    @Test
    void testLogSet_shouldAddNothing_whenTheRepeatReachesAnotherWorkout() {
        Gym first = gym("ref-other-workout@test.local");
        UUID ref = UUID.randomUUID();
        ExerciseSetResponse stored = log(first, set(first, ref));
        workouts.finishWorkout(first.owner(), first.workout(), null);
        UUID template = jdbc.queryForObject("select template_session_id from workout_session where id = ?",
            UUID.class, first.workout());
        WorkoutSessionEntity other = train.startInstance(first.owner(), template);

        assertThat(workouts.logSet(first.owner(), other.getId(), set(first, ref)).getId()).isEqualTo(stored.getId());

        assertThat(rows("exercise_set", first.owner())).isEqualTo(1);
        assertThat(jdbc.queryForObject("select workout_session_id from exercise_set where id = ?", UUID.class,
            stored.getId())).isEqualTo(first.workout());
    }

    @Test
    void testLogSet_shouldKeepRefsApart_whenTwoUsersSendTheSameOne() {
        Gym mine = gym("ref-mine@test.local");
        Gym theirs = gym("ref-theirs@test.local");
        UUID ref = UUID.randomUUID();

        ExerciseSetResponse a = log(mine, set(mine, ref));
        ExerciseSetResponse b = log(theirs, set(theirs, ref));

        assertThat(b.getId()).isNotEqualTo(a.getId());
        assertThat(rows("exercise_set", mine.owner())).isEqualTo(1);
        assertThat(rows("exercise_set", theirs.owner())).isEqualTo(1);
    }

    @Test
    void testLogSet_shouldStoreOneSet_whenTheSameRefArrivesTwiceAtOnce() throws Exception {
        Gym g = gym("ref-race@test.local");
        UUID ref = UUID.randomUUID();

        // The second request differs on purpose: if it wrote anything, its values, its single leg or the missing
        // 98 kg its near swap would teach (WorkoutWeightGapIT) would show.
        SetLogRequest second = dropSet(g, ref);
        second.setWeightKg(new BigDecimal("95"));
        second.setReps(5);
        second.setPrescribedWeightKg(new BigDecimal("98"));
        second.setLegs(List.of(leg("30", 3)));

        List<ExerciseSetResponse> both = race("exercise_set", () -> log(g, dropSet(g, ref)), () -> log(g, second));

        ExerciseSetResponse first = both.get(0);
        ExerciseSetResponse repeat = both.get(1);
        assertThat(repeat.getId()).isEqualTo(first.getId());
        assertThat(repeat.getWeightKg()).isEqualByComparingTo("80");
        assertThat(repeat.getReps()).isEqualTo(8);
        assertThat(repeat.getLegs()).extracting(l -> l.getReps()).containsExactly(8, 6);
        assertThat(rows("exercise_set", g.owner())).isEqualTo(1);
        assertThat(legs(g.owner())).isEqualTo(2);
        assertThat(jdbc.queryForObject("select weight_kg from exercise_set where id = ?", BigDecimal.class,
            first.getId())).isEqualByComparingTo("80");
        assertThat(jdbc.queryForObject("select done_at from exercise_set where id = ?", OffsetDateTime.class,
            first.getId()).toInstant()).isCloseTo(first.getDoneAt().toInstant(), within(1, ChronoUnit.MILLIS));
        assertThat(rows("exercise_weight_gap", g.owner())).isZero();
    }

    // --- sport

    @Test
    void testLogSportSession_shouldReturnTheFirstSession_whenTheSameRefIsSentAgain() {
        UUID owner = databasePopulator.populateUser("ref-sport@test.local");
        UUID ref = UUID.randomUUID();

        SportSessionResponse first = sport.logSportSession(owner, bike(ref));
        SportSessionResponse again = sport.logSportSession(owner, bike(ref));

        assertThat(again.getId()).isEqualTo(first.getId());
        assertThat(again.getDuration()).isEqualTo(45);
        assertThat(again.getSport()).isEqualTo(first.getSport());
        assertThat(rows("sport_session", owner)).isEqualTo(1);
        assertThat(events.stream(SportSessionLoggedEvent.class).count()).isEqualTo(1);
    }

    @Test
    void testLogSportSession_shouldKeepEqualSessions_whenTheirRefsDifferOrAreMissing() {
        UUID owner = databasePopulator.populateUser("ref-sport-equal@test.local");

        sport.logSportSession(owner, bike(UUID.randomUUID()));
        sport.logSportSession(owner, bike(UUID.randomUUID()));
        sport.logSportSession(owner, bike(null));
        sport.logSportSession(owner, bike(null));

        assertThat(liveRows("sport_session", owner)).isEqualTo(4);
    }

    @Test
    void testLogSportSession_shouldNotBringItBack_whenItWasDeletedBeforeTheRepeat() {
        UUID owner = databasePopulator.populateUser("ref-sport-deleted@test.local");
        UUID ref = UUID.randomUUID();
        SportSessionResponse first = sport.logSportSession(owner, bike(ref));
        sport.deleteSportSession(owner, first.getId());

        assertThat(sport.logSportSession(owner, bike(ref)).getId()).isEqualTo(first.getId());

        assertThat(liveRows("sport_session", owner)).isZero();
        assertThat(rows("sport_session", owner)).isEqualTo(1);
    }

    /** The correction's own body may carry a ref too (shared schema): the PUT ignores it. */
    @Test
    void testLogSportSession_shouldKeepTheCorrection_whenItWasEditedBeforeTheRepeat() {
        UUID owner = databasePopulator.populateUser("ref-sport-edited@test.local");
        UUID ref = UUID.randomUUID();
        SportSessionResponse first = sport.logSportSession(owner, bike(ref));
        SportSessionCreateRequest correction = bike(UUID.randomUUID());
        correction.setDuration(60);
        sport.updateSportSession(owner, first.getId(), correction);

        SportSessionResponse again = sport.logSportSession(owner, bike(ref));

        assertThat(again.getId()).isEqualTo(first.getId());
        assertThat(again.getDuration()).isEqualTo(60);
        assertThat(rows("sport_session", owner)).isEqualTo(1);
    }

    @Test
    void testLogSportSession_shouldKeepRefsApart_whenTwoUsersSendTheSameOne() {
        UUID mine = databasePopulator.populateUser("ref-sport-mine@test.local");
        UUID theirs = databasePopulator.populateUser("ref-sport-theirs@test.local");
        UUID ref = UUID.randomUUID();

        assertThat(sport.logSportSession(theirs, bike(ref)).getId())
            .isNotEqualTo(sport.logSportSession(mine, bike(ref)).getId());
    }

    @Test
    void testLogSportSession_shouldStoreOneSession_whenTheSameRefArrivesTwiceAtOnce() throws Exception {
        UUID owner = databasePopulator.populateUser("ref-sport-race@test.local");
        UUID ref = UUID.randomUUID();

        SportSessionCreateRequest second = bike(ref);
        second.setDuration(90);

        List<SportSessionResponse> both = race("sport_session",
            () -> sport.logSportSession(owner, bike(ref)), () -> sport.logSportSession(owner, second));

        assertThat(both.get(1).getId()).isEqualTo(both.get(0).getId());
        assertThat(both.get(1).getDuration()).isEqualTo(45);
        assertThat(rows("sport_session", owner)).isEqualTo(1);
        assertThat(events.stream(SportSessionLoggedEvent.class).count()).isEqualTo(1);
    }

    /**
     * The second call starts while the first one's transaction still holds its fresh, uncommitted row. The first one
     * commits only after Postgres reports the second one waiting on its insert, so the two really overlap.
     */
    private <T> List<T> race(String table, Supplier<T> first, Supplier<T> second) throws Exception {
        CountDownLatch firstWrote = new CountDownLatch(1);
        CountDownLatch secondWaits = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<T> a = pool.submit(() -> new TransactionTemplate(transactionManager).execute(st -> {
                T r = first.get();
                firstWrote.countDown();
                try {
                    secondWaits.await(60, TimeUnit.SECONDS);
                } catch (InterruptedException ex) {
                    Thread.currentThread().interrupt();
                }
                return r;
            }));
            assertThat(firstWrote.await(30, TimeUnit.SECONDS)).isTrue();
            Future<T> b = pool.submit(second::get);
            awaitBlockedInsert(table);
            secondWaits.countDown();
            return List.of(a.get(30, TimeUnit.SECONDS), b.get(30, TimeUnit.SECONDS));
        } finally {
            secondWaits.countDown();
            pool.shutdownNow();
        }
    }

    private void awaitBlockedInsert(String table) throws InterruptedException {
        long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(30);
        while (System.nanoTime() < deadline) {
            Long waiting = jdbc.queryForObject("select count(*) from pg_stat_activity"
                + " where datname = current_database() and wait_event_type = 'Lock' and query ilike ?",
                Long.class, "%insert into " + table + " (%on conflict%");
            if (waiting != null && waiting > 0) {
                return;
            }
            Thread.sleep(20);
        }
        throw new AssertionError("the second request never waited on its insert into " + table);
    }
}
