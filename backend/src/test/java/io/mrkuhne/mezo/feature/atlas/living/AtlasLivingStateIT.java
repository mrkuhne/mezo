package io.mrkuhne.mezo.feature.atlas.living;

import static io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.BUDAPEST;
import static io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.DAY;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.MutableClock;
import io.mrkuhne.mezo.feature.atlas.living.service.LivingState;
import io.mrkuhne.mezo.feature.atlas.living.service.LivingStateService;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalTime;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;

/** The living state over real data and a pinned clock (Europe/Budapest, Monday 2026-12-14). */
@Import(AtlasLivingClockConfig.class)
class AtlasLivingStateIT extends AbstractIntegrationTest {

    @Autowired private LivingStateService service;
    @Autowired private MutableClock clock;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private SleepLogPopulator sleepPopulator;
    @Autowired private MealPopulator mealPopulator;
    @Autowired private RecoveryPeriodPopulator recoveryPopulator;
    @Autowired private AtlasDataUseService dataUse;
    @Autowired private JdbcTemplate jdbc;

    @AfterEach
    void resetClock() {
        clock.reset();
    }

    private UUID user(String label) {
        return databasePopulator.populateUser("atlas-living-" + label + "@test.local");
    }

    private void now(int hour, int minute) {
        clock.set(DAY, hour, minute);
    }

    private static Instant local(int hour, int minute) {
        return DAY.atTime(hour, minute).atZone(BUDAPEST).toInstant();
    }

    // ------------------------------------------------------------------ no data

    @Test
    void testState_shouldBeUnknownEverywhereAndStillSucceed_whenTheOwnerHasNoData() {
        UUID owner = user("empty");
        now(13, 0);

        LivingState s = service.state(owner, null);

        assertThat(s.recoveryState()).isEqualTo("unknown");
        assertThat(s.loadState()).isNotEqualTo("heavy").isNotEqualTo("overreaching");
        assertThat(s.energyState()).isEqualTo("unknown");
        assertThat(s.confidence()).isLessThan(0.35);
        assertThat(s.uncertainty().getLevel()).isEqualTo("insufficient");
        assertThat(s.facts().missingSignals()).contains("sleep");
        assertThat(s.primaryContext()).isEqualTo("data_missing");
        assertThat(s.attentionLevel()).isEqualTo("low");
        assertThat(s.validUntil()).isAfter(s.updatedAt());
        assertThat(s.timeOfDay()).isEqualTo("midday");
        assertThat(s.dayPhase()).isEqualTo("day");
    }

    // ------------------------------------------------------------------ workouts

    @Test
    void testState_shouldBePreWorkoutWithNextEventAndValidity_whenAWindowStartsWithinTheLeadTime() {
        UUID owner = user("pre");
        trainPopulator.createSportEvent(owner, DAY, "09:30", 60);
        now(8, 30);

        LivingState s = service.state(owner, null);

        assertThat(s.activityPhase()).isEqualTo("pre_workout");
        assertThat(s.primaryContext()).isEqualTo("workout_soon");
        assertThat(s.attentionLevel()).isEqualTo("medium");
        assertThat(s.visualMood()).isEqualTo("focused");
        assertThat(s.nextEvent()).isNotNull();
        assertThat(s.nextEvent().kind()).isEqualTo("workout");
        assertThat(s.nextEvent().minutesUntil()).isEqualTo(60);
        assertThat(s.nextEvent().startsAt()).isEqualTo(local(9, 30));
        assertThat(s.facts().workoutSoon()).isTrue();
        assertThat(s.facts().minutesUntilWorkout()).isEqualTo(60);
        // the next time-only change is the missing-sleep threshold at 09:00
        assertThat(s.validUntil()).isEqualTo(local(9, 0));
        assertThat(s.progress().planned()).isGreaterThanOrEqualTo(1);
    }

    @Test
    void testState_shouldNotBePreWorkout_whenTheWindowIsFurtherAwayThanTheLeadTime() {
        UUID owner = user("far");
        trainPopulator.createSportEvent(owner, DAY, "18:00", 60);
        now(8, 30);

        LivingState s = service.state(owner, null);

        assertThat(s.activityPhase()).isEqualTo("idle");
        assertThat(s.facts().workoutSoon()).isFalse();
        assertThat(s.nextEvent().kind()).isIn("workout", "checkin");
    }

    @Test
    void testState_shouldBeInWorkout_whenAnActiveWorkoutExists() {
        UUID owner = user("live");
        var meso = trainPopulator.createActiveMeso(owner);
        WorkoutSessionEntity template = trainPopulator.createTemplateDay(owner, meso.getId(), "Pull");
        trainPopulator.createWorkoutInstance(owner, template, DAY, "active");
        now(10, 15);

        LivingState s = service.state(owner, null);

        assertThat(s.activityPhase()).isEqualTo("in_workout");
        assertThat(s.primaryContext()).isEqualTo("workout_running");
        assertThat(s.motionIntensity()).isEqualTo("lively");
        assertThat(s.visualMood()).isEqualTo("focused");
    }

    @Test
    void testState_shouldBePostWorkoutUntilThePostWindowEnds_whenTheWindowIsDone() {
        UUID owner = user("post");
        trainPopulator.createSportEvent(owner, DAY, "09:00", 60);
        trainPopulator.createSportSessionAt(owner, DAY, "09:00", 60);
        now(10, 30);

        LivingState during = service.state(owner, null);
        assertThat(during.activityPhase()).isEqualTo("post_workout");
        assertThat(during.primaryContext()).isEqualTo("workout_done");
        assertThat(during.visualMood()).isEqualTo("calm");

        now(13, 5); // 10:00 end + 180 minutes = 13:00 passed
        LivingState later = service.state(owner, null);
        assertThat(later.activityPhase()).isEqualTo("idle");
    }

    @Test
    void testState_shouldBeRestDay_whenNothingIsPlanned() {
        UUID owner = user("rest");
        sleepPopulator.createSleepLog(owner, DAY, new BigDecimal("7.5"), 8);
        mealPopulator.createBareMealAt(owner, DAY, "breakfast", LocalTime.of(8, 0));
        checkInPopulator.createCheckIn(owner, DAY, "20:00", 6, 3, "ok");
        now(20, 30);

        LivingState s = service.state(owner, null);

        assertThat(s.activityPhase()).isEqualTo("rest_day");
        assertThat(s.facts().dayType()).isEqualTo("rest");
        assertThat(s.primaryContext()).isEqualTo("rest_day");
        assertThat(s.timeOfDay()).isEqualTo("evening");
        assertThat(s.dayPhase()).isEqualTo("wind_down");
        assertThat(s.visualMood()).isEqualTo("restorative");
    }

    // ------------------------------------------------------------------ recovery mode

    @Test
    void testState_shouldBeRecoveryModeAndStill_whenARecoveryPeriodCoversTheDay() {
        UUID owner = user("recovery");
        recoveryPopulator.open(owner, Reason.ILLNESS, DAY.minusDays(1), RecoveryPeriodEntity.Estimate.FEW_DAYS);
        trainPopulator.createSportEvent(owner, DAY, "09:30", 60);
        now(9, 0);

        LivingState s = service.state(owner, null);

        assertThat(s.activityPhase()).isEqualTo("recovery_mode");
        assertThat(s.primaryContext()).isEqualTo("recovery_mode");
        assertThat(s.attentionLevel()).isEqualTo("high");
        assertThat(s.visualMood()).isEqualTo("restorative");
        assertThat(s.motionIntensity()).isEqualTo("still");
        assertThat(s.facts().dayType()).isEqualTo("recovery");
    }

    // ------------------------------------------------------------------ check-ins and energy

    @Test
    void testState_shouldBeCheckinDueThenNot_whenTheSlotIsAnsweredOrItsWindowPasses() {
        UUID owner = user("checkin");
        sleepPopulator.createSleepLog(owner, DAY, new BigDecimal("7.5"), 8);
        mealPopulator.createBareMealAt(owner, DAY, "breakfast", LocalTime.of(8, 0));
        trainPopulator.createSportEvent(owner, DAY, "17:00", 60);
        now(10, 30);

        LivingState due = service.state(owner, null);
        assertThat(due.primaryContext()).isEqualTo("checkin_due");
        assertThat(due.attentionLevel()).isEqualTo("medium");
        assertThat(due.nextEvent().kind()).isEqualTo("checkin");
        assertThat(due.nextEvent().minutesUntil()).isZero();

        checkInPopulator.createCheckIn(owner, DAY, "10:00", 6, 3, "ok");
        LivingState answered = service.state(owner, null);
        assertThat(answered.primaryContext()).isNotEqualTo("checkin_due");

        now(12, 0); // 10:00 slot + 120 minutes
        assertThat(service.state(owner, null).facts().checkinDue()).isFalse();
    }

    @Test
    void testState_shouldCompareEnergyWithTheOwnBaseline_whenEnoughDaysExist() {
        UUID owner = user("energy");
        for (int i = 1; i <= 10; i++) {
            checkInPopulator.createCheckIn(owner, DAY.minusDays(i), "10:00", 5 + (i % 2), 3, "base");
        }
        checkInPopulator.createCheckIn(owner, DAY, "10:00", 9, 3, "today");
        now(10, 30);

        LivingState s = service.state(owner, null);

        assertThat(s.energyState()).isEqualTo("high");
        assertThat(s.evidence()).anyMatch(e -> e.getKind().equals("measurement"));

        UUID low = user("energylow");
        for (int i = 1; i <= 10; i++) {
            checkInPopulator.createCheckIn(low, DAY.minusDays(i), "10:00", 6 + (i % 2), 3, "base");
        }
        checkInPopulator.createCheckIn(low, DAY, "10:00", 2, 3, "today");
        assertThat(service.state(low, null).energyState()).isEqualTo("low");
    }

    // ------------------------------------------------------------------ dates, privacy, isolation

    @Test
    void testState_shouldReturnTheEndOfDayStateWithIdleActivity_whenTheDateIsInThePast() {
        UUID owner = user("past");
        trainPopulator.createSportEvent(owner, DAY.minusDays(1), "09:00", 60);
        now(15, 0);

        LivingState s = service.state(owner, DAY.minusDays(1));

        assertThat(s.date()).isEqualTo(DAY.minusDays(1));
        assertThat(s.activityPhase()).isEqualTo("idle");
        assertThat(s.timeOfDay()).isEqualTo("night"); // 23:59 is inside the night
        assertThat(s.dayPhase()).isEqualTo("wind_down");
        assertThat(s.nextEvent()).isNull();
        assertThat(s.facts().today()).isFalse();
        assertThat(s.validUntil()).isEqualTo(DAY.plusDays(1).atStartOfDay(BUDAPEST).toInstant());
    }

    @Test
    void testState_shouldReturn400_whenTheDateIsInTheFuture() {
        UUID owner = user("future");
        now(9, 0);

        assertThatThrownBy(() -> service.state(owner, DAY.plusDays(1)))
            .isInstanceOfSatisfying(SystemRuntimeErrorException.class,
                e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
    }

    @Test
    void testState_shouldNotLeakAnotherOwnersData_whenTwoOwnersAskTheSameDay() {
        UUID a = user("iso-a");
        UUID b = user("iso-b");
        trainPopulator.createSportEvent(a, DAY, "09:30", 60);
        now(8, 30);

        assertThat(service.state(a, null).activityPhase()).isEqualTo("pre_workout");
        LivingState other = service.state(b, null);
        assertThat(other.activityPhase()).isEqualTo("rest_day");
        assertThat(other.nextEvent() == null || "checkin".equals(other.nextEvent().kind())).isTrue();
    }

    @Test
    void testState_shouldIgnoreTraining_whenTheOwnerSwitchedTheDomainOff() {
        UUID owner = user("withheld");
        trainPopulator.createSportEvent(owner, DAY, "09:30", 60);
        dataUse.set(owner, Map.of("training", false));
        now(8, 30);

        LivingState s = service.state(owner, null);

        assertThat(s.activityPhase()).isEqualTo("idle");
        assertThat(s.facts().workoutSoon()).isFalse();
        assertThat(s.loadState()).isEqualTo("unknown");
    }

    @Test
    void testState_shouldNotShowSleepDerivedReadinessOrEvidence_whenSleepIsOffAndRecoveryIsOn() {
        UUID owner = user("sleepoff");
        sleepPopulator.createSleepLog(owner, DAY, new BigDecimal("7.5"), 8);
        dataUse.set(owner, Map.of("sleep", false, "recovery", true));
        now(10, 30);

        LivingState s = service.state(owner, null);

        assertThat(s.recoveryState()).isEqualTo("unknown");
        assertThat(s.evidence()).noneMatch(e -> e.getId().contains("SLEEP_DURATION_H"));
    }

    @Test
    void testState_shouldNotCallAModel() {
        UUID owner = user("nomodel");
        now(9, 0);
        Integer before = jdbc.queryForObject("select count(*) from llm_log_history", Integer.class);

        service.state(owner, null);
        service.state(owner, DAY.minusDays(1));

        assertThat(jdbc.queryForObject("select count(*) from llm_log_history", Integer.class)).isEqualTo(before);
    }
}
