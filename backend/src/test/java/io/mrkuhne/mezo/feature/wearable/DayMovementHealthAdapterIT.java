package io.mrkuhne.mezo.feature.wearable;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.train.service.DayMovementHealthPort;
import io.mrkuhne.mezo.feature.train.service.HealthWorkoutView;
import io.mrkuhne.mezo.feature.train.service.LoggedSession;
import io.mrkuhne.mezo.feature.train.service.LoggedSession.Kind;
import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.feature.wearable.repository.WearableWorkoutRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.HealthSamplePopulator;
import io.mrkuhne.mezo.support.populator.WearableWorkoutPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** The day movement read's Health side: de-duplication and standalone workouts (mezo-r36n9.326). */
class DayMovementHealthAdapterIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.parse("2026-11-10");

    @Autowired private DayMovementHealthPort port;
    @Autowired private WearableWorkoutPopulator populator;
    @Autowired private WearableWorkoutRepository repository;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private HealthSamplePopulator samples;

    private static Instant at(String hhmm) {
        return Instant.parse(DAY + "T" + hhmm + ":00Z");
    }

    private WearableWorkoutEntity health(UUID owner, String activity, String from, String to, int kcal, String source) {
        WearableWorkoutEntity e = populator.createWorkout(owner, UUID.randomUUID().toString(), DAY, activity, at(from), at(to));
        e.setKcal(kcal);
        e.setSourceName(source);
        return repository.saveAndFlush(e);
    }

    private static LoggedSession gym() {
        return new LoggedSession(Kind.GYM, UUID.randomUUID(), null, at("18:00"), at("19:00"), 60, null);
    }

    @Test
    void testDay_shouldKeepOneBlock_whenTwoHealthRowsMatchOneSession() {
        UUID owner = databasePopulator.populateUser("movement-a@test.local");
        health(owner, "strength", "18:01", "18:59", 300, "HUAWEI Health");
        health(owner, "strength", "18:02", "18:58", 280, "Teszt Apple Watch");
        LoggedSession session = gym();

        DayMovementHealthPort.DayHealth day = port.day(owner, DAY, List.of(session));

        assertThat(day.matched()).containsOnlyKeys(session.id());
        assertThat(day.matched().get(session.id()).kcal()).isEqualTo(300);
        assertThat(day.matched().get(session.id()).device()).isEqualTo(HealthWorkoutView.Device.HUAWEI);
        assertThat(day.standalone()).isEmpty();
    }

    @Test
    void testDay_shouldKeepTheWatchRow_whenARingAppRecordedTheSameSession() {
        UUID owner = databasePopulator.populateUser("movement-ring@test.local");
        health(owner, "strength", "18:01", "18:59", 280, "Teszt Apple Watch");
        WearableWorkoutEntity ring = health(owner, "strength", "18:00", "19:00", 340, "Oura");
        ring.setSourceBundle("com.ouraring.oura");
        repository.saveAndFlush(ring);
        LoggedSession session = gym();

        DayMovementHealthPort.DayHealth day = port.day(owner, DAY, List.of(session));

        // the ring's row has more energy, yet the watch measured the workout (mezo-r36n9.526)
        assertThat(day.matched().get(session.id()).kcal()).isEqualTo(280);
        assertThat(day.standalone()).isEmpty();
        assertThat(repository.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(owner, DAY, DAY)).hasSize(2);
    }

    @Test
    void testDay_shouldIgnoreHealthRow_whenItOverlapsUnmatched() {
        UUID owner = databasePopulator.populateUser("movement-b@test.local");
        health(owner, "walking", "18:10", "18:30", 40, "HUAWEI Health");

        DayMovementHealthPort.DayHealth day = port.day(owner, DAY, List.of(gym()));

        assertThat(day.matched()).isEmpty();
        assertThat(day.standalone()).isEmpty();
    }

    @Test
    void testDay_shouldReturnStandalone_whenHealthOnly() {
        UUID owner = databasePopulator.populateUser("movement-c@test.local");
        health(owner, "running", "07:10", "08:02", 650, "Teszt Apple Watch");

        DayMovementHealthPort.DayHealth day = port.day(owner, DAY, List.of());

        assertThat(day.standalone()).hasSize(1);
        assertThat(day.standalone().getFirst().device()).isEqualTo(HealthWorkoutView.Device.APPLE_WATCH);
    }

    @Test
    void testWorkoutDates_shouldReturnDistinctDates_whenRangeHasRows() {
        UUID owner = databasePopulator.populateUser("movement-d@test.local");
        health(owner, "running", "07:10", "08:02", 650, "x");
        health(owner, "walking", "12:00", "12:30", 80, "x");

        assertThat(port.workoutDates(owner, DAY.minusDays(3), DAY.plusDays(3))).containsExactly(DAY);
    }

    @Test
    void testHeartRate_shouldReturnBucketsInWindow() {
        UUID owner = databasePopulator.populateUser("movement-hr@test.local");
        samples.createSample(owner, "hr-before", "heart_rate", at("17:55"), 90);
        samples.createSample(owner, "hr-straddle", "heart_rate", at("17:57"), 110);
        samples.createSample(owner, "hr-1", "heart_rate", at("18:00"), 140);
        samples.createSample(owner, "hr-2", "heart_rate", at("18:05"), 160);
        samples.createSample(owner, "hr-after", "heart_rate", at("19:00"), 100);

        List<DayMovementHealthPort.HeartPoint> points = port.heartRate(owner, at("18:00"), at("18:59"));

        // The 17:55 bucket ends at the start (no overlap); the 17:57 one straddles it and stays.
        assertThat(points).extracting(DayMovementHealthPort.HeartPoint::bpm).containsExactly(110, 140, 160);
        // A sample without its own end counts as a five-minute bucket.
        assertThat(points.get(1).until()).isEqualTo(at("18:05"));
    }

    @Test
    void testRecovery_shouldPickFirstAfterEnd() {
        UUID owner = databasePopulator.populateUser("movement-hrr@test.local");
        samples.createSample(owner, "hrr-old", "hr_recovery_1min", at("12:00"), 18);
        samples.createSample(owner, "hrr-1", "hr_recovery_1min", at("19:01"), 27);
        samples.createSample(owner, "hrr-2", "hr_recovery_1min", at("19:30"), 31);

        assertThat(port.recoveryOneMinute(owner, at("19:00"))).contains(27);
        assertThat(port.recoveryOneMinute(owner, at("15:00"))).isEmpty();
    }
}
