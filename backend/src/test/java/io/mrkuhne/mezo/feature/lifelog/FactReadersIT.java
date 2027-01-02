package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.tuple;

import io.mrkuhne.mezo.feature.biometrics.checkin.entity.PainRegion;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDefRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.ReadinessChoiceEntity;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.entity.RunSessionLogEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.wearable.entity.DailyMetricEntity;
import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CalendarEventPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.DayAdjustmentPopulator;
import io.mrkuhne.mezo.support.populator.DayClosePopulator;
import io.mrkuhne.mezo.support.populator.DayMarkerPopulator;
import io.mrkuhne.mezo.support.populator.ExerciseDiscomfortPopulator;
import io.mrkuhne.mezo.support.populator.ExperimentDayPopulator;
import io.mrkuhne.mezo.support.populator.ExperimentPopulator;
import io.mrkuhne.mezo.support.populator.HabitPopulator;
import io.mrkuhne.mezo.support.populator.IntakeDayMarkPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.MedicationDosePopulator;
import io.mrkuhne.mezo.support.populator.MedicationPopulator;
import io.mrkuhne.mezo.support.populator.MentionPopulator;
import io.mrkuhne.mezo.support.populator.NeedsPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.PlannedSkipPopulator;
import io.mrkuhne.mezo.support.populator.ReadinessChoicePopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.RitualPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.DaytimeSleepPopulator;
import io.mrkuhne.mezo.support.populator.SportSlotSkipPopulator;
import io.mrkuhne.mezo.support.populator.SupplementIntakePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import io.mrkuhne.mezo.support.populator.WearableWorkoutPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import io.mrkuhne.mezo.support.populator.WorkoutDayAdjustmentPopulator;
import io.mrkuhne.mezo.techcore.text.HuText;
import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

/**
 * What each fact reader gives back (mezo-r36n9.585, spec §5.1): the record of the day in its one wording with its
 * numbers, and never a deleted, an out-of-range or somebody else's record.
 */
@Transactional
@Import({IntakeDayMarkPopulator.class, ExerciseDiscomfortPopulator.class, DayAdjustmentPopulator.class,
    DayClosePopulator.class, DayMarkerPopulator.class, ExperimentDayPopulator.class})
class FactReadersIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 10);
    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    @Autowired private List<FactReader> readers;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private EntityManager em;
    @Autowired private UserPopulator users;
    @Autowired private MealPopulator meals;
    @Autowired private WaterLogPopulator water;
    @Autowired private IntakeDayMarkPopulator intakeMarks;
    @Autowired private PantryItemPopulator pantry;
    @Autowired private SupplementIntakePopulator supplements;
    @Autowired private MedicationPopulator medications;
    @Autowired private MedicationDosePopulator doses;
    @Autowired private WeightLogPopulator weights;
    @Autowired private SleepLogPopulator sleeps;
    @Autowired private DaytimeSleepPopulator daytimeSleeps;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private TrainPopulator train;
    @Autowired private RunningPopulator running;
    @Autowired private ExerciseDiscomfortPopulator discomforts;
    @Autowired private WearableWorkoutPopulator watchWorkouts;
    @Autowired private DailyMetricPopulator dailyMetrics;
    @Autowired private CalendarEventPopulator calendar;
    @Autowired private PlannedSkipPopulator plannedSkips;
    @Autowired private SportSlotSkipPopulator sportSlotSkips;
    @Autowired private RecoveryPeriodPopulator recoveries;
    @Autowired private DayAdjustmentPopulator dayAdjustments;
    @Autowired private WorkoutDayAdjustmentPopulator setAdjustments;
    @Autowired private ReadinessChoicePopulator readiness;
    @Autowired private JournalPopulator journal;
    @Autowired private IntentionPopulator intentions;
    @Autowired private HabitPopulator habits;
    @Autowired private HabitDefRepository habitDefs;
    @Autowired private RitualPopulator rituals;
    @Autowired private DayClosePopulator dayCloses;
    @Autowired private DayMarkerPopulator dayMarkers;
    @Autowired private NeedsPopulator needs;
    @Autowired private PersonPopulator people;
    @Autowired private MentionPopulator mentions;
    @Autowired private ExperimentPopulator experiments;
    @Autowired private ExperimentDayPopulator experimentDays;

    private UUID user;

    @BeforeEach
    void owner() {
        user = users.createUser().getId();
    }

    // --- food and body -------------------------------------------------------------------------------------------

    @Test
    void mealSaysWhatWasEatenAndCountsItsItems() {
        MealEntity meal = meals.createMealWithItems(user, DAY, "lunch", at(12, 40), List.of(
            new MealPopulator.Line("Csirkemell", "320", "40", "0", "8", (short) 1),
            new MealPopulator.Line("Fehér rizs", "300", "6", "64", "1", (short) 4)));
        meal.setTitle("Csirkés rizs");
        meal.setScore(new BigDecimal("71"));
        meal.getItems().get(0).setSnapshotNova(null);
        meal.getItems().get(0).setSnapshotSaturatedFatG(new BigDecimal("2.5"));

        LifeFact fact = only(FactType.MEAL);

        assertThat(fact.sourceId()).isEqualTo(meal.getId());
        assertThat(fact.at()).isEqualTo(LocalTime.of(12, 40));
        assertThat(fact.headline()).isEqualTo("Ebéd: Csirkés rizs, 620 kcal, fehérje 46 g");
        assertThat(fact.detail()).contains("szénhidrát 64 g", "zsír 9 g, ebből telített 2,5 g", "Csirkemell 1 adag",
            "Fehér rizs 1 adag");
        assertThat(fact.headline() + fact.detail()).as("the score is the app's own verdict").doesNotContain("71");
        assertThat(fact.measures())
            .containsEntry(Measure.KCAL, 620.0).containsEntry(Measure.PROTEIN_G, 46.0)
            .containsEntry(Measure.CARBS_G, 64.0).containsEntry(Measure.FAT_G, 9.0)
            .containsEntry(Measure.NOVA_KNOWN_KCAL, 300.0).containsEntry(Measure.NOVA4_KCAL, 300.0)
            .containsEntry(Measure.MEAL_SCORE, 71.0).containsEntry(Measure.COUNT, 1.0)
            .doesNotContainKey(Measure.FIBER_G);
        staysOutWhenItShould(FactType.MEAL);
    }

    @Test
    void mealWithoutATitleIsNamedByItsItems() {
        MealEntity meal = meals.createMealWithItems(user, DAY, "snack", at(16, 0), List.of(
            new MealPopulator.Line("Alma", "80", "0", "20", "0", (short) 1)));
        meal.setTitle(" ");

        assertThat(only(FactType.MEAL).headline()).isEqualTo("Snack: Alma, 80 kcal, fehérje 0 g");
    }

    @Test
    void waterIsOneFactADay() {
        water.createWaterLog(user, DAY, 250);
        water.createWaterLog(user, DAY, 1600);
        water.createWaterLog(user, DAY.plusDays(1), 300);

        LifeFact fact = only(FactType.WATER);

        assertThat(fact.headline()).isEqualTo("Víz: 1,85 l");
        assertThat(fact.measures()).containsEntry(Measure.WATER_ML, 1850.0);
        assertThat(read(FactType.WATER, DAY, DAY.plusDays(1))).extracting(LifeFact::day)
            .containsExactly(DAY, DAY.plusDays(1));
        assertThat(read(FactType.WATER, DAY.plusDays(2), DAY.plusDays(3))).isEmpty();
        softDelete(FactType.WATER);
        assertThat(read(FactType.WATER, DAY, DAY)).isEmpty();
    }

    @Test
    void theMarkOfTheFoodLogSaysHowCompleteItIs() {
        intakeMarks.mark(user, DAY, "INCOMPLETE");
        intakeMarks.mark(user, DAY.minusDays(1), "COMPLETE");

        assertThat(only(FactType.INTAKE_MARK).headline()).isEqualTo("Étkezési napló: hiányos");
        assertThat(read(FactType.INTAKE_MARK, DAY.minusDays(1), DAY.minusDays(1))).singleElement()
            .extracting(LifeFact::headline).isEqualTo("Étkezési napló: teljes");
        softDelete(FactType.INTAKE_MARK);
        assertThat(read(FactType.INTAKE_MARK, DAY, DAY)).isEmpty();
    }

    @Test
    void supplementIsNamed() {
        UUID item = pantry.createSupplement(user, "Magnézium").getId();
        var intake = supplements.createIntake(user, item, DAY, "evening");
        intake.setTakenAt(at(21, 15));
        intake.setDose("400 mg");
        intake.setNote("lefekvés előtt");

        LifeFact fact = only(FactType.SUPPLEMENT);

        assertThat(fact.headline()).isEqualTo("Étrend-kiegészítő: Magnézium, 400 mg");
        assertThat(fact.at()).isEqualTo(LocalTime.of(21, 15));
        assertThat(fact.note()).isEqualTo("lefekvés előtt");
        staysOutWhenItShould(FactType.SUPPLEMENT);
    }

    @Test
    void doseIsOnTheDayItWasTaken() {
        UUID medication = medications.createMedication(user).getId();
        doses.createDoseAt(user, medication, DAY, at(8, 5), new BigDecimal("6.0"));

        LifeFact fact = only(FactType.MEDICATION);

        assertThat(fact.headline()).isEqualTo("Gyógyszer: Teszt gyógyszer, 6 mg beadva");
        assertThat(fact.at()).isEqualTo(LocalTime.of(8, 5));
        assertThat(fact.measures()).containsEntry(Measure.DOSE, 6.0);
        staysOutWhenItShould(FactType.MEDICATION);
    }

    @Test
    void weightKeepsTheNoteApart() {
        weights.createWeightLog(user, DAY, new BigDecimal("81.24"), "éhgyomorra");

        LifeFact fact = only(FactType.WEIGHT);

        assertThat(fact.headline()).isEqualTo("Súly: 81,2 kg");
        assertThat(fact.note()).isEqualTo("éhgyomorra");
        assertThat(fact.measures()).containsEntry(Measure.WEIGHT_KG, 81.24);
        staysOutWhenItShould(FactType.WEIGHT);
    }

    @Test
    void sleepBelongsToTheWakingDay() {
        sleeps.createSleepLog(user, DAY, "00:30", "07:45", new BigDecimal("7.25"), 8, 2, "zaj volt");

        LifeFact fact = only(FactType.SLEEP);

        assertThat(fact.headline()).isEqualTo("Alvás a megelőző éjjel: 7,3 óra, minőség 8/10");
        assertThat(fact.detail()).contains("00:30–07:45", "2 ébredés");
        assertThat(fact.note()).isEqualTo("zaj volt");
        assertThat(fact.measures()).containsEntry(Measure.SLEEP_H, 7.25).containsEntry(Measure.SLEEP_QUALITY, 8.0)
            .containsEntry(Measure.AWAKENINGS, 2.0).containsEntry(Measure.WAKEUP_HOUR, 7.75);
        assertThat(fact.measures().get(Measure.BEDTIME_HOUR)).as("after midnight the evening runs on").isEqualTo(24.5);
        staysOutWhenItShould(FactType.SLEEP);
    }

    /** mezo-r36n9.618: it is told, and no average of the nights gets a number from it. */
    @Test
    void aDaytimeSleepIsToldApartFromTheNight() {
        daytimeSleeps.createDaytimeSleep(user, DAY, "15:20", "17:05", 95);

        LifeFact fact = only(FactType.DAYTIME_SLEEP);

        assertThat(fact.headline()).isEqualTo("Nappali alvás: 95 perc, nem az éjszaka része");
        assertThat(fact.detail()).contains("15:20–17:05");
        assertThat(fact.measures()).isEmpty();
        assertThat(read(FactType.SLEEP, DAY, DAY)).isEmpty();
        staysOutWhenItShould(FactType.DAYTIME_SLEEP);
    }

    @Test
    void checkInGivesTheAnswersAndTheOwnWordsApart() {
        checkIns.createCheckIn(user, DAY, "14:00", c -> {
            c.setEnergy(6);
            c.setStress(3);
            c.setPain(true);
            c.setPainRegions(List.of(PainRegion.values()[0]));
            c.setPainIntensity(4);
            c.setNote("nehéz délelőtt");
        });

        LifeFact fact = only(FactType.CHECK_IN);

        assertThat(fact.at()).isEqualTo(LocalTime.of(14, 0));
        assertThat(fact.headline()).startsWith("Bejelentkezés: ").contains("energia 6/10", "stressz 3/10", "4/10");
        assertThat(fact.headline() + fact.detail()).doesNotContain("nehéz délelőtt");
        assertThat(fact.note()).isEqualTo("nehéz délelőtt");
        assertThat(fact.measures()).containsEntry(Measure.ENERGY, 6.0).containsEntry(Measure.STRESS, 3.0)
            .containsEntry(Measure.PAIN, 4.0).doesNotContainKey(Measure.MOOD);
        staysOutWhenItShould(FactType.CHECK_IN);
    }

    @Test
    void nothingHurtsIsZeroPain() {
        checkIns.createCheckIn(user, DAY, "08:00", c -> c.setPain(false));

        assertThat(only(FactType.CHECK_IN).measures()).containsEntry(Measure.PAIN, 0.0);
    }

    // --- movement and plan ---------------------------------------------------------------------------------------

    @Test
    void sportSaysWhatWasDoneInTheSharedWords() {
        train.createSportSession(user, DAY).setNotes("jó meccs volt");

        LifeFact fact = only(FactType.SPORT);

        assertThat(fact.at()).isEqualTo(LocalTime.of(18, 15));
        assertThat(fact.headline()).isEqualTo("Mozgás: röplabda, 90 perc, intenzitás 6,8/10");
        assertThat(fact.detail()).contains("vállterhelés 6/10");
        assertThat(fact.note()).isEqualTo("jó meccs volt");
        assertThat(fact.measures()).containsEntry(Measure.DURATION_MIN, 90.0).containsEntry(Measure.RPE, 6.8)
            .containsEntry(Measure.SHOULDER_STRAIN, 6.0).containsEntry(Measure.COUNT, 1.0);
        staysOutWhenItShould(FactType.SPORT);
    }

    @Test
    void estimatedKcalIsADerivedNumberAndAMeasuredOneIsAFact() {
        SportSessionEntity estimated = train.createSportSessionAt(user, DAY, "10:00", 60);
        estimated.setKcal(480);
        estimated.setKcalIsEstimate(true);
        SportSessionEntity measured = train.createSportSessionAt(user, DAY, "12:00", 60);
        measured.setKcal(510);
        measured.setKcalIsEstimate(false);

        List<LifeFact> facts = read(FactType.SPORT, DAY, DAY);

        assertThat(facts).extracting(LifeFact::headline).containsExactly(
            "Mozgás: röplabda, 60 perc", "Mozgás: röplabda, 60 perc, 510 kcal");
        assertThat(facts.get(0).measures()).containsEntry(Measure.KCAL_ESTIMATE, 480.0)
            .doesNotContainKey(Measure.KCAL);
        assertThat(facts.get(1).measures()).containsEntry(Measure.KCAL, 510.0);
    }

    @Test
    void gymSaysTheSessionItsSetsAndWhatHurt() {
        WorkoutSessionEntity template = train.createTemplateDay(user, train.createActiveMeso(user).getId(), "Push A");
        ExerciseEntity bench = train.createExercise(user, template.getId(), "Fekvenyomás", 0);
        WorkoutSessionEntity done = train.createWorkoutInstance(user, template, DAY, "completed", "jól ment");
        done.setStartedAt(at(17, 30));
        done.setActiveSeconds(3000);
        train.createExerciseSetFull(user, bench.getId(), done.getId(), 0, new BigDecimal("80"), 8, false).setRir(2);
        train.createExerciseSetFull(user, bench.getId(), done.getId(), 1, new BigDecimal("80"), 7, false);
        train.createExerciseSetFull(user, bench.getId(), done.getId(), 2, new BigDecimal("80"), 7, true);
        train.createFeedback(user, done.getId(), bench.getId(), 3, 3, 3);
        train.createFeedback(user, done.getId(), train.createExercise(user, template.getId(), "Tárogatás", 1).getId(),
            3, 1, 2);

        LifeFact fact = only(FactType.GYM);

        assertThat(fact.at()).isEqualTo(LocalTime.of(17, 30));
        assertThat(fact.headline()).isEqualTo("Edzés: Push A, 2 munkasorozat, 1 200 kg, 50 perc");
        assertThat(fact.detail()).contains("Fekvenyomás 2 sorozat, legjobb 80 kg × 8 (RIR 2), pumpa 3/4, sok volt",
            "ízületi fájdalom: Fekvenyomás 3/3");
        assertThat(fact.note()).isEqualTo("jól ment");
        assertThat(fact.measures()).containsEntry(Measure.VOLUME_KG, 1200.0).containsEntry(Measure.SETS, 2.0)
            .containsEntry(Measure.DURATION_MIN, 50.0).containsEntry(Measure.JOINT_PAIN, 3.0)
            .containsEntry(Measure.WORKLOAD, 2.5);
        staysOutWhenItShould(FactType.GYM);
    }

    @Test
    void whatHeWroteToASetStandsNextToWhatHeWroteToTheSession() {
        WorkoutSessionEntity template = train.createTemplateDay(user, train.createActiveMeso(user).getId(), "Push A");
        ExerciseEntity bench = train.createExercise(user, template.getId(), "Fekvenyomás", 0);
        WorkoutSessionEntity done = train.createWorkoutInstance(user, template, DAY, "completed", "jól ment");
        train.createExerciseSetFull(user, bench.getId(), done.getId(), 0, new BigDecimal("80"), 8, false)
            .setNote("húzott a bal vállam");

        assertThat(only(FactType.GYM).note()).isEqualTo("jól ment; Fekvenyomás: húzott a bal vállam");
    }

    /** Editing a day of the plan replaces its exercises; the finished session still says what he did. */
    @Test
    void anExerciseTakenOutOfThePlanKeepsItsNameInTheFinishedSession() {
        WorkoutSessionEntity template = train.createTemplateDay(user, train.createActiveMeso(user).getId(), "Push A");
        ExerciseEntity bench = train.createExercise(user, template.getId(), "Fekvenyomás", 0);
        WorkoutSessionEntity done = train.createWorkoutInstance(user, template, DAY, "completed");
        train.createExerciseSetFull(user, bench.getId(), done.getId(), 0, new BigDecimal("80"), 8, false);
        em.flush();
        jdbc.update("update exercise set is_deleted = true where id = ?", bench.getId());
        em.clear();

        assertThat(only(FactType.GYM).detail()).startsWith("Fekvenyomás 1 sorozat");
    }

    @Test
    void anExerciseThatFeltBadIsAFactOfItsOwn() {
        discomforts.discomfort(user, DAY, "n:Vállnyomás");

        LifeFact fact = only(FactType.GYM);

        assertThat(fact.headline()).isEqualTo("Nem esett jól egy gyakorlat: Vállnyomás");
        assertThat(fact.measures()).as("not a session").doesNotContainKey(Measure.COUNT);
        assertThat(read(FactType.GYM, DAY.plusDays(1), DAY.plusDays(2))).isEmpty();
    }

    @Test
    void runSaysItsRoundsAndEffort() {
        UUID block = running.createBlock(user, "Őszi blokk", "active").getId();
        running.createRunLog(user, block, 1, "w1-sprint", DAY, 6, 8, 60, null, 30).setNotes("szélben");

        LifeFact fact = only(FactType.RUN);

        assertThat(fact.headline()).isEqualTo("Futás: 30 perc, 6 kör, intenzitás 8/10");
        assertThat(fact.detail()).contains("pulzusmegnyugvás 60 mp");
        assertThat(fact.note()).isEqualTo("szélben");
        assertThat(fact.measures()).containsEntry(Measure.DURATION_MIN, 30.0).containsEntry(Measure.ROUNDS, 6.0)
            .containsEntry(Measure.RPE, 8.0).containsEntry(Measure.HR_RECOVERY_S, 60.0);
        staysOutWhenItShould(FactType.RUN);
    }

    @Test
    void estimatedCaloriesOfARunAreNotToldAsMeasured() {
        UUID block = running.createBlock(user, "Őszi blokk", "active").getId();
        RunSessionLogEntity run = running.createRunLog(user, block, 1, "w1-sprint", DAY, 6, 8, 60, null, 30);
        run.setKcal(280);
        run.setKcalIsEstimate(true);

        LifeFact fact = only(FactType.RUN);

        assertThat(fact.headline()).doesNotContain("280");
        assertThat(fact.measures()).containsEntry(Measure.KCAL_ESTIMATE, 280.0).doesNotContainKey(Measure.KCAL);
    }

    @Test
    void watchWorkoutIsToldAsAMeasurement() {
        WearableWorkoutEntity w = watchWorkouts.createWorkout(user, "hk-1", DAY, "Running", at(7, 0), at(7, 32));
        w.setKcal(310);
        w.setAvgHr(148);
        w.setDistanceM(5200);

        LifeFact fact = only(FactType.WATCH_WORKOUT);

        assertThat(fact.at()).isEqualTo(LocalTime.of(7, 0));
        assertThat(fact.headline()).isEqualTo("Az óra szerint: futás, 32 perc, 310 kcal, 5,2 km, átlagpulzus 148");
        assertThat(fact.measures()).containsEntry(Measure.KCAL, 310.0).containsEntry(Measure.DISTANCE_M, 5200.0)
            .containsEntry(Measure.AVG_HR, 148.0).containsEntry(Measure.COUNT, 1.0);
        staysOutWhenItShould(FactType.WATCH_WORKOUT);
    }

    @Test
    void watchWorkoutThatIsALoggedOneIsNotCountedTwice() {
        train.createSportSessionAt(user, DAY, "18:00", 60);
        WearableWorkoutEntity w = watchWorkouts.createWorkout(user, "hk-2", DAY, "Volleyball", at(18, 1), at(19, 0));
        w.setKcal(480);
        w.setDistanceM(900);
        w.setAvgHr(131);

        LifeFact fact = only(FactType.WATCH_WORKOUT);

        assertThat(fact.headline()).contains("59 perc", "480 kcal");
        assertThat(fact.detail()).isEqualTo("ugyanaz, mint a naplózott mozgás");
        assertThat(fact.measures()).as("what adds up is counted at the logged one").containsOnlyKeys(Measure.AVG_HR);
    }

    @Test
    void dailyMetricGivesTheWatchesNumbers() {
        DailyMetricEntity m = dailyMetrics.createDay(user, DAY, 8432, 58);
        m.setActiveKcal(520);

        LifeFact fact = only(FactType.DAILY_METRIC);

        assertThat(fact.headline()).isEqualTo("Napi óraadat: 8 432 lépés, nyugalmi pulzus 58, 520 aktív kcal");
        assertThat(fact.measures()).containsEntry(Measure.STEPS, 8432.0).containsEntry(Measure.RESTING_HR, 58.0)
            .containsEntry(Measure.ACTIVE_KCAL, 520.0);
        staysOutWhenItShould(FactType.DAILY_METRIC);
    }

    @Test
    void calendarEventIsItsTimeAndItsQuotedTitle() {
        calendar.createEvent(user, DAY, "Negyedéves\n megbeszélés „B” csapat", at(10, 0), at(11, 30));

        LifeFact fact = only(FactType.CALENDAR_EVENT);

        assertThat(fact.at()).isEqualTo(LocalTime.of(10, 0));
        assertThat(fact.headline()).as("somebody else's words: one line that cannot close its own quotation")
            .isEqualTo("Naptári elfoglaltság, 90 perc: „Negyedéves megbeszélés „B’ csapat”");
        assertThat(fact.note()).as("not his own words").isEmpty();
        assertThat(fact.measures()).containsEntry(Measure.DURATION_MIN, 90.0);
        staysOutWhenItShould(FactType.CALENDAR_EVENT);
    }

    @Test
    void allDayCalendarEventHasNoTimeAndNoLength() {
        calendar.createEvent(user, DAY, "Szabadság", at(0, 0), at(23, 59)).setAllDay(true);

        LifeFact fact = only(FactType.CALENDAR_EVENT);

        assertThat(fact.at()).isNull();
        assertThat(fact.headline()).isEqualTo("Naptári elfoglaltság, egész nap: „Szabadság”");
        assertThat(fact.measures()).doesNotContainKey(Measure.DURATION_MIN);
    }

    @Test
    void oneOffSportEventIsPlanned() {
        train.createSportEvent(user, DAY, "19:00", 90);

        LifeFact fact = only(FactType.SPORT_EVENT);

        assertThat(fact.status()).isEqualTo(FactStatus.PLANNED);
        assertThat(fact.at()).isEqualTo(LocalTime.of(19, 0));
        assertThat(fact.headline()).isEqualTo("Terv: egyszeri sportesemény, röplabda, meccs, 90 perc");
        staysOutWhenItShould(FactType.SPORT_EVENT);
    }

    @Test
    void plannedSessionsAreTheDaysGymSportAndRun() {
        LocalDate today = LocalDate.now(ZONE);
        int dow = today.getDayOfWeek().getValue() - 1;
        WorkoutSessionEntity template = train.createTemplateDay(user, train.createActiveMeso(user).getId(),
            List.of("Hét", "Ked", "Sze", "Csü", "Pén", "Szo", "Vas").get(dow));
        train.createExercise(user, template.getId(), "Fekvenyomás", 0);
        train.createGymSlot(user, dow, "17:00");
        train.createScheduleSlot(user, dow, "19:30", 90, "training");
        running.createBlockAnchored(user, today, 4, 1, 1, dow, "07:00");

        List<LifeFact> facts = read(FactType.PLANNED_SESSION, today, today);

        assertThat(facts).allMatch(f -> f.status() == FactStatus.PLANNED);
        assertThat(facts).extracting(LifeFact::at)
            .containsExactlyInAnyOrder(LocalTime.of(17, 0), LocalTime.of(19, 30), LocalTime.of(7, 0));
        assertThat(facts).extracting(LifeFact::headline).anySatisfy(h -> assertThat(h).startsWith("Terv: edzés, "))
            .contains("Terv: röplabda, 90 perc").anySatisfy(h -> assertThat(h).startsWith("Terv: futás"));
        assertThat(facts).extracting(LifeFact::detail).anySatisfy(d -> assertThat(d).contains("Fekvenyomás 3 sorozat"));
        assertThat(read(FactType.PLANNED_SESSION, today.minusDays(7), today.minusDays(7)))
            .as("the timetable did not exist a week ago").isEmpty();

        plannedSkips.create(user, today, PlannedSkipEntity.Kind.GYM, null, null, null, PlannedSkipEntity.Reason.TIRED);
        assertThat(read(FactType.PLANNED_SESSION, today, today)).extracting(LifeFact::headline)
            .noneSatisfy(h -> assertThat(h).startsWith("Terv: edzés"));
    }

    @Test
    void skipSaysWhatAndWhy() {
        PlannedSkipEntity skip = plannedSkips.create(user, DAY, PlannedSkipEntity.Kind.GYM, null, null, null,
            PlannedSkipEntity.Reason.TIRED);
        skip.setReasonText("alig aludtam");

        LifeFact fact = only(FactType.SKIP);

        assertThat(fact.status()).isEqualTo(FactStatus.SKIPPED);
        assertThat(fact.headline()).isEqualTo("Kihagyva: edzés, ok: fáradt");
        assertThat(fact.note()).isEqualTo("alig aludtam");
        staysOutWhenItShould(FactType.SKIP);
    }

    @Test
    void aSportSlotSkippedTwiceIsToldOnce() {
        sportSlotSkips.createSkip(user, 2, "18:00", DAY);
        plannedSkips.create(user, DAY, PlannedSkipEntity.Kind.SPORT, 2, "18:00", null, PlannedSkipEntity.Reason.TRAVEL);
        sportSlotSkips.createSkip(user, 2, "20:00", DAY);

        assertThat(read(FactType.SKIP, DAY, DAY)).extracting(LifeFact::headline)
            .containsExactlyInAnyOrder("Kihagyva: sport, ok: úton van", "Kihagyva: sport");
    }

    @Test
    void recoveryIsAFactOfEveryDayItCovers() {
        RecoveryPeriodEntity period = recoveries.ended(user, PlannedSkipEntity.Reason.ILLNESS, DAY.minusDays(1),
            DAY.plusDays(1));
        recoveries.release(period, DAY, true);

        assertThat(read(FactType.RECOVERY, DAY.minusDays(3), DAY.plusDays(3))).extracting(LifeFact::day, LifeFact::headline)
            .containsExactly(
                tuple(DAY.minusDays(1), "Kímélő mód: beteg, 1. nap"),
                tuple(DAY, "Kímélő mód: beteg, 2. nap, erre a napra feloldotta"));
        softDelete(FactType.RECOVERY);
        assertThat(read(FactType.RECOVERY, DAY, DAY)).isEmpty();
    }

    /** How long he will be ill nobody knows: next week's plan must not read it as fact. */
    @Test
    void aRecoveryThatStillLastsIsToldUntilToday() {
        LocalDate today = LocalDate.now(ZONE);
        recoveries.open(user, PlannedSkipEntity.Reason.ILLNESS, today.minusDays(1), RecoveryPeriodEntity.Estimate.TODAY);

        assertThat(read(FactType.RECOVERY, today.minusDays(3), today.plusDays(7))).extracting(LifeFact::day)
            .containsExactly(today.minusDays(1), today);
    }

    @Test
    void changesOfTheDayAreToldOnlyWhenAccepted() {
        dayAdjustments.adjustment(user, DAY, "SHIFT_BEDTIME", "active", Map.of("night", DAY.toString(), "bedtime", "22:30"));
        dayAdjustments.adjustment(user, DAY, "SHORTEN_SESSION", "undone", Map.of("date", DAY.toString(), "minutes", 40));
        setAdjustments.createAdjustment(user, DAY, (short) -1);
        readiness.createChoice(user, DAY, ReadinessChoiceEntity.Choice.LIGHTEN);

        assertThat(read(FactType.DAY_ADJUSTMENT, DAY, DAY)).extracting(LifeFact::headline).containsExactlyInAnyOrder(
            "Módosítás: lefekvés ezen az estén 22:30-kor",
            "Módosítás: gyakorlatonként 1 sorozattal kevesebb",
            "Reggeli döntés: könnyebb nap");
        dayAdjustments.adjustment(user, DAY.minusDays(1), "MOVE_SESSION_DAY", "active", Map.of("templateSessionId",
            UUID.randomUUID().toString(), "fromDate", DAY.minusDays(1).toString(), "toDate", DAY.toString()));
        assertThat(read(FactType.DAY_ADJUSTMENT, DAY.minusDays(1), DAY.minusDays(1))).extracting(LifeFact::headline)
            .containsExactly("Módosítás: az edzés átkerült erre a napra: " + HuText.day(DAY));
        assertThat(read(FactType.DAY_ADJUSTMENT, DAY.plusDays(1), DAY.plusDays(3))).isEmpty();
        assertThat(reader(FactType.DAY_ADJUSTMENT).read(users.createUser().getId(), DAY, DAY)).isEmpty();
    }

    @Test
    void anUnreadableChangeOfTheDayDoesNotHideTheOthers() {
        dayAdjustments.adjustment(user, DAY, "SHORTEN_SESSION", "active", Map.of("date", DAY.toString()));
        dayAdjustments.adjustment(user, DAY, "LIGHTEN_SESSION", "done", Map.of("date", DAY.toString(), "setsFactor", 0.7));

        assertThat(read(FactType.DAY_ADJUSTMENT, DAY, DAY)).extracting(LifeFact::headline)
            .containsExactly("Módosítás: az edzés a sorozatok 70%-ára könnyítve");
    }

    // --- mind and day --------------------------------------------------------------------------------------------

    @Test
    void journalKeepsTheOwnWordsApart() {
        journal.createEntry(user, DAY, "Ma nehezen indult.", "quickinput");

        LifeFact fact = only(FactType.JOURNAL);

        assertThat(fact.headline()).isEqualTo("Naplóbejegyzés");
        assertThat(fact.note()).isEqualTo("Ma nehezen indult.");
        staysOutWhenItShould(FactType.JOURNAL);
    }

    @Test
    void gratitudeKeepsTheOwnWordsApart() {
        journal.createGratitude(user, DAY, "A reggeli csend.", "recovery");

        LifeFact fact = only(FactType.GRATITUDE);

        assertThat(fact.headline()).isEqualTo("Hála");
        assertThat(fact.detail()).isEqualTo("terület: regeneráció");
        assertThat(fact.note()).isEqualTo("A reggeli csend.");
        staysOutWhenItShould(FactType.GRATITUDE);
    }

    @Test
    void decisionAndItsOutcomeAreFactsOfTheirOwnDays() {
        journal.createReviewedDecision(user, DAY.minusDays(14), "Korábban fekszem", 4, "bevált", at(9, 30));

        assertThat(read(FactType.DECISION, DAY.minusDays(14), DAY.minusDays(14))).singleElement()
            .satisfies(f -> assertThat(f.headline()).isEqualTo("Döntés: Korábban fekszem"))
            .satisfies(f -> assertThat(f.measures()).as("not known that day").doesNotContainKey(Measure.OUTCOME));
        LifeFact outcome = only(FactType.DECISION);
        assertThat(outcome.headline()).as("it was not decided today")
            .isEqualTo("Korábbi döntés (" + HuText.day(DAY.minusDays(14)) + ") kimenete: Korábban fekszem, 4/5");
        assertThat(outcome.at()).isEqualTo(LocalTime.of(9, 30));
        assertThat(outcome.note()).isEqualTo("bevált");
        assertThat(outcome.measures()).containsEntry(Measure.OUTCOME, 4.0);
        staysOutWhenItShould(FactType.DECISION);
    }

    @Test
    void intentionIsTheFocusAndHowItWent() {
        intentions.focus(user, DAY, "Türelem");
        intentions.reflection(user, DAY, "partial");

        assertThat(read(FactType.INTENTION, DAY, DAY)).extracting(LifeFact::headline)
            .containsExactlyInAnyOrder("Napi fókusz: Türelem", "Napi szándék sikerült: részben");
        assertThat(read(FactType.INTENTION, DAY.plusDays(1), DAY.plusDays(2))).isEmpty();
        softDelete(FactType.INTENTION);
        assertThat(read(FactType.INTENTION, DAY, DAY)).extracting(LifeFact::headline)
            .containsExactly("Napi szándék sikerült: részben");
    }

    @Test
    void habitIsDoneOrMissedAndAnUntouchedOneSaysNothing() {
        List<HabitDefEntity> defs = habitDefs.findByCreatedByAndDeletedFalseOrderByPositionAsc(user);
        assertThat(defs).isEmpty();
        habits.row(user, DAY.minusDays(9), "x", "pending");
        defs = habitDefs.findByCreatedByAndDeletedFalseOrderByPositionAsc(user);
        HabitDayEntity done = habits.row(user, DAY, defs.get(0).getHabitKey(), "done");
        done.setDoneAt(at(6, 45));
        habits.row(user, DAY, defs.get(1).getHabitKey(), "missed");
        habits.row(user, DAY, defs.get(2).getHabitKey(), "pending");

        assertThat(read(FactType.HABIT, DAY, DAY)).extracting(LifeFact::headline, LifeFact::status, LifeFact::at)
            .containsExactlyInAnyOrder(
                tuple("Szokás megvolt: " + defs.get(0).getTitle(), FactStatus.DONE, LocalTime.of(6, 45)),
                tuple("Szokás kimaradt: " + defs.get(1).getTitle(), FactStatus.SKIPPED, null));
        assertThat(read(FactType.HABIT, DAY.plusDays(1), DAY.plusDays(2))).isEmpty();
        softDelete(FactType.HABIT);
        assertThat(read(FactType.HABIT, DAY, DAY)).isEmpty();
    }

    @Test
    void ritualIsAFactOnceClosed() {
        rituals.openDay(user, DAY.minusDays(1), "még nyitva");
        rituals.closedDay(user, DAY).setReflectionText("jó nap volt");

        assertThat(read(FactType.RITUAL, DAY.minusDays(1), DAY.minusDays(1))).isEmpty();
        LifeFact fact = only(FactType.RITUAL);
        assertThat(fact.headline()).isEqualTo("Esti rituálé megvolt");
        assertThat(fact.note()).isEqualTo("jó nap volt");
        staysOutWhenItShould(FactType.RITUAL);
    }

    @Test
    void dayCloseGivesTheOwnersJudgementAndNeverTheAiLine() {
        dayCloses.close(user, DAY, 4, 6, "Korán lefeküdni", "partial").setBoopLine("AI mondat");

        LifeFact fact = only(FactType.DAY_CLOSE);

        assertThat(fact.headline()).isEqualTo("Napzárás: a nap 4/5, esti energia 6/10, a cél részben sikerült");
        assertThat(fact.note()).as("the goal is his own sentence").isEqualTo("cél: Korán lefeküdni");
        assertThat(fact.detail()).isEmpty();
        assertThat(fact.toString()).doesNotContain("AI mondat");
        dayCloses.close(user, DAY.plusDays(5), 3, null, null, "done");
        assertThat(read(FactType.DAY_CLOSE, DAY.plusDays(5), DAY.plusDays(5))).singleElement()
            .satisfies(f -> assertThat(f.headline()).isEqualTo("Napzárás: a nap 3/5, a cél sikerült"));
        assertThat(fact.measures()).containsEntry(Measure.DAY_RATING, 4.0).containsEntry(Measure.ENERGY, 6.0);
        staysOutWhenItShould(FactType.DAY_CLOSE);
    }

    @Test
    void dayMarkerCountsTheDrinks() {
        dayMarkers.marker(user, DAY, "ALCOHOL", 2);
        dayMarkers.marker(user, DAY, "CAFFEINE", 3);

        List<LifeFact> facts = read(FactType.DAY_MARKER, DAY, DAY);

        assertThat(facts).extracting(LifeFact::headline).containsExactly("Alkohol: 2 ital", "Koffein: 3 adag");
        assertThat(facts.get(0).measures()).containsEntry(Measure.ALCOHOL, 2.0);
        assertThat(facts.get(1).measures()).containsEntry(Measure.CAFFEINE, 3.0);
        softDelete(FactType.DAY_MARKER);
        assertThat(read(FactType.DAY_MARKER, DAY, DAY)).isEmpty();
    }

    @Test
    void needsAreTheSixRings() {
        needs.needsDay(user, DAY, new int[] {70, 50, 80, 40, 60, 90}, 3, false, 0, 0);

        LifeFact fact = only(FactType.NEEDS);

        assertThat(fact.headline()).isEqualTo("Életjelek: energia 70%, hidratáció 50%, pihenés 80%, mozgás 40%, "
            + "lélek 60%, rend 90%");
        assertThat(fact.measures()).containsEntry(Measure.NEED_LEVEL, 65.0);
        staysOutWhenItShould(FactType.NEEDS);
    }

    @Test
    void mentionNamesThePerson() {
        UUID anna = people.createPerson(user, "Anna").getId();
        mentions.createMention(user, anna, at(18, 0), "positive").setExcerpt("Annával vacsoráztam.");

        LifeFact fact = only(FactType.MENTION);

        assertThat(fact.headline()).isEqualTo("Említés: Anna");
        assertThat(fact.at()).isEqualTo(LocalTime.of(18, 0));
        assertThat(fact.note()).isEqualTo("Annával vacsoráztam.");
        assertThat(fact.toString()).as("the tone is the app's own reading").doesNotContain("positive");
        staysOutWhenItShould(FactType.MENTION);
    }

    @Test
    void mentionJustAfterMidnightIsOnItsLocalDay() {
        UUID anna = people.createPerson(user, "Anna").getId();
        mentions.createMention(user, anna, at(0, 20), "neutral");

        assertThat(only(FactType.MENTION).at()).isEqualTo(LocalTime.of(0, 20));
        assertThat(read(FactType.MENTION, DAY.minusDays(1), DAY.minusDays(1))).isEmpty();
    }

    @Test
    void experimentDaySaysWhetherItWasDone() {
        ExperimentEntity experiment = experiments.active(user, "sleep_quality", "up", DAY.minusDays(2), 14);
        experimentDays.day(user, experiment.getId(), DAY, true);
        experimentDays.day(user, experiment.getId(), DAY.minusDays(1), false);

        LifeFact fact = only(FactType.EXPERIMENT_DAY);

        assertThat(fact.headline()).isEqualTo("Kísérlet napja (" + experiment.getTitle() + "): megcsinálta");
        assertThat(fact.measures()).containsEntry(Measure.DONE, 1.0);
        assertThat(read(FactType.EXPERIMENT_DAY, DAY.minusDays(1), DAY.minusDays(1))).singleElement()
            .satisfies(f -> assertThat(f.headline()).endsWith("nem csinálta meg"))
            .satisfies(f -> assertThat(f.measures()).containsEntry(Measure.DONE, 0.0));
        softDelete(FactType.EXPERIMENT_DAY);
        assertThat(read(FactType.EXPERIMENT_DAY, DAY, DAY)).isEmpty();
    }

    // --- all of them ---------------------------------------------------------------------------------------------

    @Test
    void everyTypeHasExactlyOneReader() {
        assertThat(readers).extracting(FactReader::type).containsExactlyInAnyOrder(FactType.values());
    }

    // --- helpers -------------------------------------------------------------------------------------------------

    private LifeFact only(FactType type) {
        List<LifeFact> facts = read(type, DAY, DAY);
        assertThat(facts).as(type + " on its day").hasSize(1);
        LifeFact fact = facts.getFirst();
        assertThat(fact.type()).isEqualTo(type);
        assertThat(fact.day()).isEqualTo(DAY);
        assertThat(fact.recordedAt()).as("when it was logged").isNotNull();
        return fact;
    }

    /** The common rules of every reader: the range, the owner and a deleted record. */
    private void staysOutWhenItShould(FactType type) {
        assertThat(read(type, DAY.minusDays(3), DAY.minusDays(1))).as("earlier days").isEmpty();
        assertThat(read(type, DAY.plusDays(1), DAY.plusDays(3))).as("later days").isEmpty();
        assertThat(reader(type).read(users.createUser().getId(), DAY, DAY)).as("somebody else's").isEmpty();
        softDelete(type);
        assertThat(read(type, DAY, DAY)).as("deleted").isEmpty();
    }

    private void softDelete(FactType type) {
        em.flush();
        assertThat(jdbc.update("update " + type.sourceTable() + " set is_deleted = true where created_by = ?", user))
            .isPositive();
        em.clear();
    }

    private List<LifeFact> read(FactType type, LocalDate from, LocalDate to) {
        em.flush();
        return reader(type).read(user, from, to);
    }

    private FactReader reader(FactType type) {
        return readers.stream().filter(r -> r.type() == type).findFirst()
            .orElseThrow(() -> new AssertionError("no reader for " + type));
    }

    private static Instant at(int hour, int minute) {
        return DAY.atTime(hour, minute).atZone(ZONE).toInstant();
    }
}
