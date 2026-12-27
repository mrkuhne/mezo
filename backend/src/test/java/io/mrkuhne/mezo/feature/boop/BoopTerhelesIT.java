package io.mrkuhne.mezo.feature.boop;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.BoopBrief;
import io.mrkuhne.mezo.api.dto.BoopTerheles;
import io.mrkuhne.mezo.feature.boop.service.BoopBriefService;
import io.mrkuhne.mezo.feature.boop.service.BoopDay;
import io.mrkuhne.mezo.feature.boop.service.BoopDayAssembler;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.wearable.repository.DailyMetricRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WearableWorkoutPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/** Boop S2 Terhelés (mezo-r36n9.288.2): today's load from the logs, and the score on the day brief. */
@Transactional
@ActiveProfiles("companion-fake")
class BoopTerhelesIT extends AbstractIntegrationTest {

    private static final ZoneId BUDAPEST = ZoneId.of("Europe/Budapest");
    private static final LocalDate DAY = LocalDate.parse("2026-11-10");
    /** 08:30 Budapest on DAY. */
    private static final Instant NOW = LocalDateTime.of(DAY, LocalTime.of(8, 30)).atZone(BUDAPEST).toInstant();

    @Autowired private BoopDayAssembler assembler;
    @Autowired private BoopBriefService briefs;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private TrainPopulator train;
    @Autowired private WearableWorkoutPopulator workoutPopulator;
    @Autowired private DailyMetricPopulator metricPopulator;
    @Autowired private DailyMetricRepository metrics;
    @Autowired private WorkoutSessionRepository workoutSessions;
    @Autowired private SportSessionRepository sportSessions;

    @Test
    void todayLoadCountsEachSessionOnceWithItsEffort() {
        UUID user = databasePopulator.populateUser("terheles-load@test.local");
        var meso = train.createActiveMeso(user);
        var kedd = train.createWorkoutSession(user, meso.getId(), "Kedd", "Legs 1", 1, "active");
        var instance = train.createWorkoutInstance(user, kedd, DAY, "completed");
        instance.setStartedAt(local(18, 0));
        instance.setFinishedAt(local(19, 10));
        workoutSessions.saveAndFlush(instance);
        var squat = train.createExercise(user, instance.getId(), "Guggolás", 0);
        train.createLoggedSet(user, squat.getId(), instance.getId(), 0, "100", 6, 2, local(18, 10));
        train.createLoggedSet(user, squat.getId(), instance.getId(), 1, "100", 6, 2, local(18, 15));
        train.createLoggedSet(user, squat.getId(), instance.getId(), 2, "100", 5, 5, local(18, 20));
        // the matched strength workout lends nothing extra: the gym log is the truth
        workoutPopulator.createWorkout(user, "hk-t1", DAY, "traditionalStrengthTraining", local(18, 0),
            local(19, 10));
        var volley = train.createSportSessionAt(user, DAY, "07:00", 90);
        volley.setRpe(new BigDecimal("7.0"));
        sportSessions.saveAndFlush(volley);
        // an unmatched walk counts on its own, without an effort value
        workoutPopulator.createWorkout(user, "hk-t2", DAY, "walking", local(12, 0), local(12, 30));

        BoopDay d = assembler.assemble(user, DAY);

        assertThat(d.todayLoad()).hasSize(3);
        assertThat(d.todayLoad()).anySatisfy(i -> {
            assertThat(i.kind()).isEqualTo("gym");
            assertThat(i.minutes()).isEqualTo(70);
            assertThat(i.rpe()).isEqualTo(7.0); // 10 − mean RIR (2, 2, 5 → 3)
            assertThat(i.sets()).isEqualTo(3);
        });
        assertThat(d.todayLoad()).anySatisfy(i -> {
            assertThat(i.kind()).isEqualTo("sport");
            assertThat(i.minutes()).isEqualTo(90);
            assertThat(i.rpe()).isEqualTo(7.0);
        });
        assertThat(d.todayLoad()).anySatisfy(i -> {
            assertThat(i.kind()).isEqualTo("walk");
            assertThat(i.minutes()).isEqualTo(30);
            assertThat(i.rpe()).isNull();
        });
    }

    @Test
    void aLoggedWalkIsMovementAndItsHealthCopyCountsOnce() {
        // mezo-r36n9.547: „Séta” answered on an imported walk — one walk, not a training session
        UUID user = databasePopulator.populateUser("terheles-walk@test.local");
        var walk = train.createSportSessionAt(user, DAY, "12:00", 40);
        walk.setSport("walking");
        walk.setRpe(new BigDecimal("3.0"));
        sportSessions.saveAndFlush(walk);
        workoutPopulator.createWorkout(user, "hk-w1", DAY, "walking", local(12, 0), local(12, 40));

        assertThat(assembler.assemble(user, DAY).todayLoad()).singleElement().satisfies(i -> {
            assertThat(i.kind()).isEqualTo("walk");
            assertThat(i.minutes()).isEqualTo(40);
        });
    }

    @Test
    void timelessSportLogAndItsWatchWorkoutCountOnce() {
        UUID user = databasePopulator.populateUser("terheles-timeless@test.local");
        var volley = train.createSportSessionNoTime(user, DAY, 120);
        volley.setSport("volleyball");
        volley.setRpe(new BigDecimal("7.0"));
        sportSessions.saveAndFlush(volley);
        workoutPopulator.createWorkout(user, "hk-t3", DAY, "volleyball", local(18, 0), local(20, 0));

        BoopDay d = assembler.assemble(user, DAY);

        assertThat(d.todayLoad()).singleElement().satisfies(i -> {
            assertThat(i.kind()).isEqualTo("sport");
            assertThat(i.minutes()).isEqualTo(120);
            assertThat(i.rpe()).isEqualTo(7.0);
        });
    }

    @Test
    void briefCarriesNoDataNeverZero_whenTheDayIsEmpty() {
        UUID user = databasePopulator.populateUser("terheles-empty@test.local");

        BoopTerheles t = briefs.get(user, DAY, NOW).getTerheles();

        assertThat(t).isNotNull();
        assertThat(t.getScore()).isNull();
        assertThat(t.getState()).isEqualTo(BoopTerheles.StateEnum.NODATA);
    }

    @Test
    void storedBriefFollowsTheLiveDay_withoutARegeneration() {
        UUID user = databasePopulator.populateUser("terheles-live@test.local");
        var today = metricPopulator.createDay(user, DAY, 3000, 55);

        BoopBrief first = briefs.get(user, DAY, NOW);
        assertThat(first.getTerheles().getScore()).isEqualTo(11);
        assertThat(first.getTerheles().getState()).isEqualTo(BoopTerheles.StateEnum.LEARNING); // no Regeneráció yet
        assertThat(first.getTerheles().getTargetMin()).isNull();

        today.setSteps(10000);
        metrics.saveAndFlush(today);
        BoopBrief second = briefs.get(user, DAY, NOW.plusSeconds(600));

        assertThat(second.getGeneratedAt().toInstant()).isEqualTo(first.getGeneratedAt().toInstant());
        assertThat(second.getTerheles().getScore()).isEqualTo(25); // the movement cap
    }

    @Test
    void sportHistorySetsThePersonalScaleAndTheWeek() {
        UUID user = databasePopulator.populateUser("terheles-personal@test.local");
        // nine 120-minute matches at RPE 5 in the basis weeks, a clock-less log among them, and one today
        for (int i = 0; i < 9; i++) {
            LocalDate d = DAY.minusDays(8 + 3L * i);
            match(i == 0 ? train.createSportSessionNoTime(user, d, 120) : train.createSportSessionAt(user, d, "18:00", 120));
        }
        match(train.createSportSessionAt(user, DAY, "07:00", 120));
        // a Huawei-like strength workout nobody logged, with no heart rate, yesterday
        var strength = workoutPopulator.createWorkout(user, "hk-t9", DAY.minusDays(1), "strength",
            local(18, 0).minusSeconds(86_400), local(19, 40).minusSeconds(86_400));

        BoopDay d = assembler.assemble(user, DAY);
        assertThat(d.loadHistory()).hasSize(BoopDay.LOAD_HISTORY_DAYS);
        assertThat(d.loadHistory().getFirst().date()).isEqualTo(DAY.minusDays(BoopDay.LOAD_HISTORY_DAYS));
        assertThat(d.loadHistory().getLast().items()).singleElement().satisfies(i -> {
            assertThat(i.kind()).isEqualTo("strength");
            assertThat(i.minutes()).isEqualTo(100);
            assertThat(i.kcal()).isEqualTo(strength.getKcal());
        });
        assertThat(d.yesterdayLoad().minutes()).isEqualTo(100);

        BoopTerheles t = briefs.get(user, DAY, NOW).getTerheles();
        assertThat(t.getPersonal()).isTrue();
        assertThat(t.getScore()).isBetween(70, 76); // a typical match day, not a hard one
        assertThat(t.getWeek()).isNotNull();
    }

    private void match(io.mrkuhne.mezo.feature.train.entity.SportSessionEntity s) {
        s.setRpe(new BigDecimal("5.0"));
        sportSessions.saveAndFlush(s);
    }

    private static Instant local(int hour, int minute) {
        return LocalDateTime.of(DAY, LocalTime.of(hour, minute)).atZone(BUDAPEST).toInstant();
    }
}
