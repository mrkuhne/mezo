package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.DayMovementResponse;
import io.mrkuhne.mezo.api.dto.MovementBlock;
import io.mrkuhne.mezo.api.dto.MovementDaysResponse;
import io.mrkuhne.mezo.api.dto.MovementCrossEffect;
import io.mrkuhne.mezo.api.dto.MovementEnergy;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayService;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.feature.wearable.repository.WearableWorkoutRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.BiometricProfilePopulator;
import io.mrkuhne.mezo.support.populator.HealthSamplePopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WearableWorkoutPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/** „Aznapi mozgás” read over HTTP (mezo-r36n9.326). Invented values only. */
class DayMovementApiIT extends ApiIntegrationTest {

    private static final LocalDate DAY = LocalDate.parse("2026-11-10");

    @Autowired private TrainPopulator train;
    @Autowired private WearableWorkoutPopulator wearable;
    @Autowired private WearableWorkoutRepository wearableRepository;
    @Autowired private WorkoutSessionRepository sessions;
    @Autowired private ExerciseSetRepository setRepository;
    @Autowired private BiometricProfilePopulator profiles;
    @Autowired private WeightLogPopulator weights;
    @Autowired private KajaDayService kajaDayService;
    @Autowired private HealthSamplePopulator samples;
    @Autowired private MealPopulator meals;
    @Autowired private PantryItemPopulator pantry;

    private static Instant at(LocalDate day, String hhmm) {
        return Instant.parse(day + "T" + hhmm + ":00Z");
    }

    private WorkoutSessionEntity template(UUID owner) {
        MesocycleEntity meso = train.createMesocycle(owner, "Hyp 06", "active");
        return train.createWorkoutSession(owner, meso.getId(), "Kedd", "Felsőtest", 0, "planned");
    }

    /** A completed instance 17:00–18:00 UTC with three bench sets of 100 kg × reps. */
    private WorkoutSessionEntity gym(UUID owner, WorkoutSessionEntity template, LocalDate day, int... reps) {
        WorkoutSessionEntity w = train.createWorkoutInstance(owner, template, day, "completed");
        w.setStartedAt(at(day, "17:00"));
        w.setFinishedAt(at(day, "18:00"));
        w.setActiveSeconds(3300);
        w.setStars(new BigDecimal("4.0"));
        w.setVerdict("Erős nap.");
        sessions.saveAndFlush(w);
        ExerciseEntity bench = train.createExercise(owner, template.getId(), "Fekvenyomás", 0);
        for (int i = 0; i < reps.length; i++) {
            ExerciseSetEntity s = train.createExerciseSetFull(owner, bench.getId(), w.getId(), i,
                new BigDecimal("100.00"), reps[i], false);
            s.setRir(2);
            setRepository.saveAndFlush(s);
        }
        return w;
    }

    private WearableWorkoutEntity health(UUID owner, String activity, String from, String to, Integer kcal,
                                         Integer avgHr, String source) {
        WearableWorkoutEntity e = wearable.createWorkout(owner, UUID.randomUUID().toString(), DAY, activity,
            at(DAY, from), at(DAY, to));
        e.setKcal(kcal);
        e.setAvgHr(avgHr);
        e.setSourceName(source);
        e.setDistanceM("running".equals(activity) ? 8200 : null);
        return wearableRepository.saveAndFlush(e);
    }

    private DayMovementResponse read(HttpHeaders headers, LocalDate day) {
        return getForBody("/api/train/movement/" + day, headers, HttpStatus.OK, DayMovementResponse.class);
    }

    @Test
    void testGetDayMovement_shouldReturn401_whenUnauthenticated() {
        getForBody("/api/train/movement/" + DAY, new HttpHeaders(), HttpStatus.UNAUTHORIZED, String.class);
    }

    @Test
    void testGetDayMovement_shouldReturnGymBlockWithWatchKcal_whenHealthMatches() {
        RegisteredUser u = registerUser("movement-gym");
        gym(u.id(), template(u.id()), DAY, 10, 8, 6);
        health(u.id(), "strength", "17:01", "17:59", 360, null, "HUAWEI Health");

        DayMovementResponse day = read(u.headers(), DAY);

        assertThat(day.getBlocks()).hasSize(1);
        MovementBlock b = day.getBlocks().getFirst();
        assertThat(b.getKind()).isEqualTo(MovementBlock.KindEnum.GYM);
        assertThat(b.getEnergy().getKcal()).isEqualTo(360);
        assertThat(b.getEnergy().getSource()).isEqualTo(MovementEnergy.SourceEnum.WATCH);
        assertThat(b.getDevice()).isEqualTo(MovementBlock.DeviceEnum.HUAWEI);
        assertThat(b.getStars()).isEqualByComparingTo("4.0");
        assertThat(b.getVolumeKg()).isEqualTo(2400);
        assertThat(b.getEffort().getScore()).isEqualTo(8);
        assertThat(b.getExercises()).singleElement().satisfies(e -> assertThat(e.getSets()).hasSize(3));
        assertThat(day.getBurned().getKcal())
            .isEqualTo(kajaDayService.day(u.id(), DAY, false).getEnergy().getActiveKcal());
        assertThat(day.getCardio()).isNull();
        assertThat(day.getMuscular().getVolumeKg()).isEqualTo(2400);
    }

    @Test
    void testGetDayMovement_shouldShowBlockWithoutTimes_whenStartedAtNull() {
        RegisteredUser u = registerUser("movement-notime");
        WorkoutSessionEntity w = train.createWorkoutInstance(u.id(), template(u.id()), DAY, "completed");
        w.setDurationEst(50);
        sessions.saveAndFlush(w);

        MovementBlock b = read(u.headers(), DAY).getBlocks().getFirst();

        assertThat(b.getStartAt()).isNull();
        assertThat(b.getMinutes()).isEqualTo(50);
    }

    @Test
    void testGetDayMovement_shouldReturnHealthOnlyBlock_whenNoLog() {
        RegisteredUser u = registerUser("movement-run");
        profiles.create(u.id());
        weights.createWeightLog(u.id(), DAY.minusDays(1), new BigDecimal("80.0"));
        health(u.id(), "running", "06:00", "06:50", 640, 150, "Teszt Apple Watch");

        DayMovementResponse day = read(u.headers(), DAY);

        MovementBlock b = day.getBlocks().getFirst();
        assertThat(b.getKind()).isEqualTo(MovementBlock.KindEnum.HEALTH);
        assertThat(b.getDistanceM()).isEqualTo(8200);
        assertThat(b.getAvgHr()).isEqualTo(150);
        assertThat(b.getDevice()).isEqualTo(MovementBlock.DeviceEnum.APPLE_WATCH);
        assertThat(day.getCardio()).isNotNull();
        assertThat(day.getCardio().getFromSamples()).isFalse();
        assertThat(day.getMovementMinutes()).isEqualTo(50);
    }

    @Test
    void testGetDayMovement_shouldHideCardio_whenNoHeartData() {
        RegisteredUser u = registerUser("movement-noheart");
        profiles.create(u.id());
        gym(u.id(), template(u.id()), DAY, 10);
        health(u.id(), "strength", "17:01", "17:59", 300, null, "HUAWEI Health");

        assertThat(read(u.headers(), DAY).getCardio()).isNull();
    }

    @Test
    void testGetDayMovement_shouldCompareWithPreviousSameDay_whenEarlierInstanceExists() {
        RegisteredUser u = registerUser("movement-compare");
        WorkoutSessionEntity t = template(u.id());
        gym(u.id(), t, DAY.minusDays(7), 10, 10);          // 2000 kg, 20 reps
        gym(u.id(), t, DAY, 10, 10, 10);                    // 3000 kg, 30 reps

        MovementBlock b = read(u.headers(), DAY).getBlocks().getFirst();

        assertThat(b.getComparison().getDate()).isEqualTo(DAY.minusDays(7));
        assertThat(b.getComparison().getVolumePct()).isEqualTo(50);
        assertThat(b.getComparison().getRepsDelta()).isEqualTo(10);
        assertThat(b.getComparison().getMinutesDelta()).isZero();
    }

    /** In a block that alternates two weeks the same workout stands on several days (mezo-r36n9.593). */
    @Test
    void testGetDayMovement_shouldCompareWithTheWorkoutsLastTime_whenItStandsOnSeveralDays() {
        RegisteredUser u = registerUser("movement-ab");
        MesocycleEntity meso = train.createMesocycle(u.id(), "Váltott", "active");
        UUID workout = UUID.randomUUID();
        WorkoutSessionEntity weekA = lettered(u.id(), meso, "Hét", 0, "A", workout);
        WorkoutSessionEntity weekB = lettered(u.id(), meso, "Sze", 9, "B", workout);
        gym(u.id(), weekA, DAY.minusDays(14), 10, 10, 10, 10);
        gym(u.id(), weekB, DAY.minusDays(5), 10, 10);       // 2000 kg
        gym(u.id(), weekA, DAY, 10, 10, 10);                // 3000 kg

        MovementBlock b = read(u.headers(), DAY).getBlocks().getFirst();

        assertThat(b.getComparison().getDate()).isEqualTo(DAY.minusDays(5));
        assertThat(b.getComparison().getVolumePct()).isEqualTo(50);
    }

    private WorkoutSessionEntity lettered(UUID owner, MesocycleEntity meso, String label, int index, String letter, UUID key) {
        WorkoutSessionEntity day = train.createWorkoutSession(owner, meso.getId(), label, "Egész test", index, "planned");
        day.setWeekVariant(letter);
        day.setWorkoutKey(key);
        return sessions.saveAndFlush(day);
    }

    @Test
    void testGetDayMovement_shouldReturnEmptyBlocks_whenRestDay() {
        RegisteredUser u = registerUser("movement-rest");

        DayMovementResponse day = read(u.headers(), DAY);

        assertThat(day.getBlocks()).isEmpty();
        assertThat(day.getWorkoutCount()).isZero();
        assertThat(day.getBurned()).isNull();
    }

    @Test
    void testGetDayMovement_shouldNotLeakForeignRows_whenOtherUserTrained() {
        RegisteredUser a = registerUser("movement-a");
        RegisteredUser b = registerUser("movement-b");
        gym(b.id(), template(b.id()), DAY, 10);
        train.createSportSession(b.id(), DAY);
        health(b.id(), "running", "06:00", "06:50", 640, 150, "x");

        assertThat(read(a.headers(), DAY).getBlocks()).isEmpty();
        assertThat(getForBody("/api/train/movement?from=" + DAY.minusDays(3) + "&to=" + DAY, a.headers(), HttpStatus.OK,
            MovementDaysResponse.class).getDates()).isEmpty();
    }

    @Test
    void testListMovementDays_shouldIncludeHealthOnlyDay() {
        RegisteredUser u = registerUser("movement-days");
        health(u.id(), "running", "06:00", "06:50", 640, null, "x");
        train.createSportSession(u.id(), DAY.minusDays(2));

        MovementDaysResponse days = getForBody("/api/train/movement?from=" + DAY.minusDays(5) + "&to=" + DAY,
            u.headers(), HttpStatus.OK, MovementDaysResponse.class);

        assertThat(days.getDates()).containsExactly(DAY.minusDays(2), DAY);
    }

    @Test
    void testListMovementDays_shouldReturn400_whenFromAfterTo() {
        RegisteredUser u = registerUser("movement-bad");
        getForBody("/api/train/movement?from=" + DAY + "&to=" + DAY.minusDays(1), u.headers(), HttpStatus.BAD_REQUEST,
            String.class);
    }

    @Test
    void testGetDayMovement_shouldReturnHeart_whenSamplesExist() {
        RegisteredUser u = registerUser("movement-heart");
        profiles.create(u.id());
        weights.createWeightLog(u.id(), DAY.minusDays(1), new BigDecimal("80.0"));
        health(u.id(), "running", "06:00", "06:30", 400, 150, "Teszt Apple Watch");
        int[] bpm = {120, 150, 160, 165, 170, 175};
        for (int i = 0; i < bpm.length; i++) {
            samples.createSample(u.id(), "hr-" + i, "heart_rate", at(DAY, "06:00").plusSeconds(i * 300L), bpm[i]);
        }
        samples.createSample(u.id(), "hrr", "hr_recovery_1min", at(DAY, "06:31"), 29);

        DayMovementResponse day = read(u.headers(), DAY);

        MovementBlock b = day.getBlocks().getFirst();
        assertThat(b.getHeart()).isNotNull();
        assertThat(b.getHeart().getPoints()).hasSize(6);
        assertThat(b.getHeart().getZones().stream().mapToInt(z -> z.getSeconds()).sum()).isEqualTo(1800);
        assertThat(b.getHeart().getRecovery1min()).isEqualTo(29);
        assertThat(day.getCardio().getFromSamples()).isTrue();
    }

    @Test
    void testGetDayMovement_shouldOmitHeart_whenHuaweiGymHasNoSamples() {
        RegisteredUser u = registerUser("movement-heart-none");
        profiles.create(u.id());
        weights.createWeightLog(u.id(), DAY.minusDays(1), new BigDecimal("80.0"));
        gym(u.id(), template(u.id()), DAY, 10);
        health(u.id(), "strength", "17:01", "17:59", 300, null, "HUAWEI Health");

        assertThat(read(u.headers(), DAY).getBlocks().getFirst().getHeart()).isNull();
    }

    @Test
    void testGetDayMovement_shouldAddProteinNote_whenGymBlockAndMeals() {
        RegisteredUser u = registerUser("movement-protein");
        profiles.create(u.id());
        weights.createWeightLog(u.id(), DAY.minusDays(1), new BigDecimal("80.0"));
        gym(u.id(), template(u.id()), DAY, 10);
        meals.createPantryMeal(u.id(), pantry.createFoodWithNutrients(u.id(), "Csirkemell"), DAY);

        DayMovementResponse day = read(u.headers(), DAY);

        var macros = kajaDayService.day(u.id(), DAY, false).getMacros();
        assertThat(macros.getTargetP()).isPositive();
        assertThat(day.getCrossEffects()).filteredOn(c -> c.getKind() == MovementCrossEffect.KindEnum.PROTEIN)
            .singleElement().satisfies(c -> {
                assertThat(c.getProteinG()).isEqualTo(macros.getP());
                assertThat(c.getProteinTargetG()).isEqualTo(macros.getTargetP());
            });
    }

    @Test
    void testGetDayMovement_shouldOmitProteinNote_whenSportOnly() {
        RegisteredUser u = registerUser("movement-protein-run");
        profiles.create(u.id());
        weights.createWeightLog(u.id(), DAY.minusDays(1), new BigDecimal("80.0"));
        health(u.id(), "running", "06:00", "06:50", 640, 150, "Teszt Apple Watch");
        meals.createPantryMeal(u.id(), pantry.createFoodWithNutrients(u.id(), "Csirkemell"), DAY);

        assertThat(read(u.headers(), DAY).getCrossEffects())
            .noneMatch(c -> c.getKind() == MovementCrossEffect.KindEnum.PROTEIN);
    }
}
