package io.mrkuhne.mezo.feature.companion.tools;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.entity.RefsEnvelope;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.medication.entity.MedicationEntity;
import io.mrkuhne.mezo.feature.medication.service.MedicationCycleService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.RunningBlockEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.GoalPlanLinkPopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.support.populator.HabitPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.LifeGoalPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.MedicationDosePopulator;
import io.mrkuhne.mezo.support.populator.MedicationPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.ProtocolPopulator;
import io.mrkuhne.mezo.support.populator.RecipePopulator;
import io.mrkuhne.mezo.support.populator.RitualPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.populator.PlannedSkipPopulator;
import io.mrkuhne.mezo.support.populator.SportSlotSkipPopulator;
import io.mrkuhne.mezo.support.populator.SupplementIntakePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import io.mrkuhne.mezo.support.populator.WorkoutDayAdjustmentPopulator;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/**
 * V0.5 tool batch — deterministic, LLM-free render tests (the ContextSnapshotAssemblerIT idiom).
 * Tools are called directly with a hand-built ToolContext; the audit assertions prove the refs
 * each tool contributes.
 */
@Transactional
@ActiveProfiles("companion-fake")
class CompanionToolsRenderIT extends AbstractIntegrationTest {

    @Autowired private WorkoutSessionRepository workoutSessionRepository;
    @Autowired private ContextSnapshotAssembler contextSnapshotAssembler;
    @Autowired private BiometricsTools biometricsTools;
    @Autowired private TrainTools trainTools;
    @Autowired private FuelTools fuelTools;
    @Autowired private GoalTools goalTools;
    @Autowired private MedicationTools medicationTools;
    @Autowired private PracticeTools practiceTools;
    @Autowired private InsightsTools insightsTools;
    @Autowired private LifeGoalTools lifeGoalTools;
    @Autowired private HabitPopulator habitPopulator;
    @Autowired private IntentionPopulator intentionPopulator;
    @Autowired private RitualPopulator ritualPopulator;
    @Autowired private GoalPopulator goalPopulator;
    @Autowired private GoalPlanLinkPopulator goalPlanLinkPopulator;
    @Autowired private MedicationPopulator medicationPopulator;
    @Autowired private MedicationDosePopulator medicationDosePopulator;
    @Autowired private UserPopulator userPopulator;
    @Autowired private WeightLogPopulator weightLogPopulator;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private SleepGoalPopulator sleepGoalPopulator;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private io.mrkuhne.mezo.feature.train.repository.MesocycleRepository mesocycleRepository;
    @Autowired private WorkoutDayAdjustmentPopulator workoutDayAdjustmentPopulator;
    @Autowired private SportSlotSkipPopulator sportSlotSkipPopulator;
    @Autowired private PlannedSkipPopulator plannedSkipPopulator;
    @Autowired private io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator recoveryPeriodPopulator;
    @Autowired private RunningPopulator runningPopulator;
    @Autowired private PantryItemPopulator pantryItemPopulator;
    @Autowired private MealPopulator mealPopulator;
    @Autowired private WaterLogPopulator waterLogPopulator;
    @Autowired private ProtocolPopulator protocolPopulator;
    @Autowired private SupplementIntakePopulator supplementIntakePopulator;
    @Autowired private RecipePopulator recipePopulator;
    @Autowired private PatternPopulator patternPopulator;
    @Autowired private LifeGoalPopulator lifeGoalPopulator;

    private ToolCallAudit audit;

    private ToolContext ctx(UUID userId) {
        audit = new ToolCallAudit(6, 10);
        return new ToolContext(Map.of(ToolContexts.USER_ID, userId, ToolContexts.AUDIT, audit));
    }

    @Test
    void testGetWeightTrend_shouldRenderNincsAdat_whenNoWeighIns() {
        UUID owner = userPopulator.createUser().getId();
        String out = biometricsTools.getWeightTrend(4, ctx(owner));
        assertThat(out).isEqualTo("Súlytrend (4 hét): nincs adat");
        assertThat(audit.toRefsEnvelope()).isNull();
    }

    @Test
    void testGetWeightTrend_shouldRenderTrendAndWeeklyPoints_whenHistoryExists() {
        UUID owner = userPopulator.createUser().getId();
        for (int i = 0; i < 21; i++) {
            weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(20 - i),
                    BigDecimal.valueOf(88.0 - i * 0.1));
        }
        String out = biometricsTools.getWeightTrend(2, ctx(owner));
        assertThat(out).startsWith("Súlytrend (2 hét): trendsúly ").contains(" kg")
                .contains("Heti trendpontok: ", "teljes EWMA-sor", "nem az utolsó hét", "EWMA-pontok üteme");
        assertThat(audit.toRefsEnvelope().refs())
                .extracting(r -> r.kind()).containsExactly("WeightTrend");
    }

    /**
     * mezo-a64t: the weight tools and the context snapshot's [Profil] line render the SAME body
     * weights and weekly rates into the SAME conversation. The card that shipped read
     * "83.3 kg … 83.694 kg … heti -0.244 kg" — decimal POINTS in Hungarian prose at gram
     * precision, one card above a "4,5 óra". Every figure here is one the model quotes back, so
     * every one goes through the Hungarian display formatter: a body weight at one decimal, a
     * weekly rate at two. The whole payload is asserted free of "." — the ISO dates use dashes, so
     * a "." can only be a mis-rendered figure, and one missed call site is the entire defect.
     */
    @Test
    void testGetWeightTrend_shouldRenderEveryFigureWithHungarianDecimals_whenHistoryExists() {
        UUID owner = userPopulator.createUser().getId();
        for (int i = 0; i < 21; i++) {
            weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(20 - i),
                    BigDecimal.valueOf(88.0 - i * 0.1));
        }

        String out = biometricsTools.getWeightTrend(2, ctx(owner));

        assertThat(out).doesNotContainPattern("\\d\\.\\d");
        assertThat(out).matches("(?s).*trendsúly \\d+,\\d kg.*")
                .matches("(?s).*heti ütem -?\\d+,\\d{2} kg.*")
                .matches("(?s).*\\(-?\\d+,\\d{2}%/hét\\).*")
                .matches("(?s).*Heti trendpontok: .*\\d+,\\d kg.*");
    }

    /** Exact source precision remains available alongside the compact display weight. */
    @Test
    void testGetWeightLog_shouldPreserveExactMeasurementAlongsideDisplay_whenGramPrecisionLogged() {
        UUID owner = userPopulator.createUser().getId();
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(1), new BigDecimal("85.437"));

        String out = biometricsTools.getWeightLog(7, ctx(owner));

        assertThat(out).contains(": 85,4 kg").contains("pontos mérés: 85,437 kg");
    }

    @Test
    void testGetWeightLog_shouldRenderNincsAdat_whenNoWeighInsInWindow() {
        UUID owner = userPopulator.createUser().getId();
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(40), new BigDecimal("88.0"));
        String out = biometricsTools.getWeightLog(7, ctx(owner));
        assertThat(out).isEqualTo("Napi súlymérések (utolsó 7 nap): nincs adat");
        assertThat(audit.toRefsEnvelope()).isNull();
    }

    @Test
    void testGetWeightLog_shouldListRawDailyRowsNewestFirst_andClampDays_whenHistoryExists() {
        UUID owner = userPopulator.createUser().getId();
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(1), new BigDecimal("85.4"));
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(2), new BigDecimal("86.1"));
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(40), new BigDecimal("88.0"));

        String out = biometricsTools.getWeightLog(90, ctx(owner)); // clamps to max-window-days=30

        assertThat(out).startsWith("Napi súlymérések (utolsó 30 nap):")
                .contains(LocalDate.now().minusDays(1) + ": 85,4 kg")
                .contains(LocalDate.now().minusDays(2) + ": 86,1 kg")
                .doesNotContain("88,0 kg");
        // newest first — the day-1 line precedes the day-2 line
        assertThat(out.indexOf(LocalDate.now().minusDays(1).toString()))
                .isLessThan(out.indexOf(LocalDate.now().minusDays(2).toString()));
        assertThat(audit.toRefsEnvelope().refs()).extracting(r -> r.kind()).containsOnly("Weight");
    }

    @Test
    void testGetWeightLog_shouldRenderDayOverDayDelta_whenConsecutiveDaysExist() {
        UUID owner = userPopulator.createUser().getId();
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(1), new BigDecimal("85.4"));
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(2), new BigDecimal("86.1"));

        String out = biometricsTools.getWeightLog(7, ctx(owner));

        // the newest row's delta against the row below it: 85.4 - 86.1 = -0.7
        // mezo-a64t: a weight delta is a body weight, so a Hungarian comma at one decimal —
        // huNum renders the minus itself, the explicit "+" prefix only guards the positive case
        assertThat(out).contains("-0,7 kg");
    }

    @Test
    void testGetRecovery_shouldListWindowedRowsNewestFirst_andClampDays_whenScopeSleep() {
        UUID owner = userPopulator.createUser().getId();
        sleepLogPopulator.createSleepLog(owner, LocalDate.now().minusDays(1), new BigDecimal("7.5"), 4);
        sleepLogPopulator.createSleepLog(owner, LocalDate.now().minusDays(40), new BigDecimal("6.0"), 2);
        String out = biometricsTools.getRecovery("sleep", 90, null, null, null, ctx(owner));
        // clamps to max-window-days=30
        assertThat(out).startsWith("Alvás (utolsó 30 nap):")
                .contains(LocalDate.now().minusDays(1) + ": 7,5 h, minőség 4/10")
                .doesNotContain(LocalDate.now().minusDays(40).toString());
        assertThat(audit.toRefsEnvelope().refs()).extracting(r -> r.kind()).containsExactly("Sleep");
    }

    @Test
    void testGetRecovery_shouldRenderNincsAdat_whenScopeAndDaysNullAndNoSleepLogs() {
        // null scope defaults to "sleep", null days defaults to 7 — both defaults exercised at once.
        String out = biometricsTools.getRecovery(
                null, null, null, null, null, ctx(userPopulator.createUser().getId()));
        assertThat(out).isEqualTo("Alvás (utolsó 7 nap): nincs adat");
    }

    @Test
    void testGetRecovery_shouldRenderTargetAnchorAndRegularityBand_whenScopeSleepGoal() {
        UUID owner = userPopulator.createUser().getId();
        // 450 min (7h30m) target, WAKE-anchored at 06:45 -> derived bed 23:15, ±15 min regularity band.
        sleepGoalPopulator.goal(owner);

        String out = biometricsTools.getRecovery("sleep-goal", null, null, null, null, ctx(owner));

        assertThat(out).isEqualTo(
                "Alvási cél: 7ó 30p alvás, ébredés 06:45, lefekvés 23:15; szabályosság ±15 perc");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("SleepGoal", "06:45"));
    }

    @Test
    void testGetRecovery_shouldRenderWellbeingReadingsAcrossWindow_whenScopeCheckins() {
        UUID owner = userPopulator.createUser().getId();
        // CheckInPopulator#createCheckIn hardcodes body=3, mental=3.
        checkInPopulator.createCheckIn(owner, LocalDate.now().minusDays(1), "08:00", 7, 3, "Délután fejfájás");
        checkInPopulator.createCheckIn(owner, LocalDate.now().minusDays(40), "08:00", 9, 1, null);

        String out = biometricsTools.getRecovery("checkins", null, null, null, null, ctx(owner));
        // default window: 7 days

        assertThat(out).startsWith("Bejelentkezések (utolsó 7 nap):")
                .contains(LocalDate.now().minusDays(1) + " 08:00: energia 7/10, stressz 3/10, testi frissesség 3/10 (1 = nagyon fáradt, 10 = egyáltalán nem fáradt), fejtisztaság 3/10")
                .contains("Délután fejfájás")
                .doesNotContain(LocalDate.now().minusDays(40).toString());
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("CheckIn", LocalDate.now().minusDays(1).toString()));
    }

    /** Check-in 2.0 (mezo-ck2): the tool prints the same shared line as the snapshot. */
    @Test
    void testGetRecovery_shouldRenderCheckIn2Items_whenScopeCheckins() {
        UUID owner = userPopulator.createUser().getId();
        checkInPopulator.createCheckIn(owner, LocalDate.now(), "10:00", c -> {
            c.setMotivation(2);
            c.setHunger(8);
            c.setPain(false);
        });

        String out = biometricsTools.getRecovery("checkins", null, null, null, null, ctx(owner));

        assertThat(out).contains(LocalDate.now() + " 10:00: nem fáj semmi, motiváció 2/10, éhség 8/10");
    }

    @Test
    void testGetRecovery_shouldRenderNincsAdat_whenScopeCheckinsAndEmpty() {
        assertThat(biometricsTools.getRecovery(
                "checkins", null, null, null, null, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Bejelentkezések (utolsó 7 nap): nincs adat");
    }

    @Test
    void testGetTrainingLog_shouldReturnLatestMeaningfulSession_whenLatestCompletedSessionIsEmpty() {
        UUID owner = userPopulator.createUser().getId();
        var meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        var template = trainPopulator.createWorkoutSession(owner, meso.getId(), "Pull", "pull", 0, "planned");
        var old = trainPopulator.createWorkoutInstance(owner, template, LocalDate.now().minusDays(20), "completed");
        var oldEx = trainPopulator.createExercise(owner, old.getId(), "Régi gyakorlat", 0);
        trainPopulator.createLoggedSet(owner, oldEx.getId(), old.getId(), 0, "20", 8, 2, Instant.now());
        var latest = trainPopulator.createWorkoutInstance(owner, template, LocalDate.now().minusDays(1), "completed");
        var ex = trainPopulator.createExercise(owner, latest.getId(), "Legutóbbi lehúzás", 0);
        trainPopulator.createLoggedSet(owner, ex.getId(), latest.getId(), 0, "50", 10, 0, Instant.now());
        var empty = trainPopulator.createWorkoutInstance(owner, template, LocalDate.now(), "completed");
        var other = userPopulator.createUser().getId();
        var foreignMeso = trainPopulator.createMesocycle(other, "Másé", "active");
        var foreignTemplate = trainPopulator.createWorkoutSession(other, foreignMeso.getId(), "Másé", "pull", 0, "planned");
        var foreign = trainPopulator.createWorkoutInstance(other, foreignTemplate, LocalDate.now(), "completed");
        var foreignEx = trainPopulator.createExercise(other, foreign.getId(), "IDEGEN", 0);
        trainPopulator.createLoggedSet(other, foreignEx.getId(), foreign.getId(), 0, "90", 10, 0, Instant.now());

        String out = trainTools.getTrainingLog("latest", 30, ctx(owner));

        assertThat(out).contains("Legutóbbi lehúzás", "50 kg × 10", "RIR 0", latest.getId().toString())
                .contains("Üres lezárt alkalom", empty.getId().toString())
                .doesNotContain("Régi gyakorlat", "IDEGEN");
        String history = trainTools.getTrainingLog("gym", 30, ctx(owner));
        assertThat(history.indexOf(latest.getId().toString())).isLessThan(history.indexOf(old.getId().toString()));
    }

    @Test
    void testGetTrainingLog_shouldSeparateWorkingAndWarmupSets_whenSummarizingLoad() {
        UUID owner = userPopulator.createUser().getId();
        var meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        var template = trainPopulator.createWorkoutSession(owner, meso.getId(), "Pull", "pull", 0, "planned");
        var exercise = trainPopulator.createExercise(owner, template.getId(), "Lehúzás", 0);
        trainPopulator.completedInstanceWithSets(owner, template.getId(), exercise.getId(), sets -> {
            sets.add(trainPopulator.set("warmup", new BigDecimal("20"), 5, 4));
            sets.add(trainPopulator.set("working", new BigDecimal("50"), 10, 1));
            sets.add(trainPopulator.set("working", new BigDecimal("50"), 8, 0));
            var skipped = trainPopulator.set("working", new BigDecimal("50"), 8, 0);
            skipped.setSkipped(true);
            sets.add(skipped);
        });

        for (String scope : List.of("gym", "latest")) {
            assertThat(trainTools.getTrainingLog(scope, 7, ctx(owner)))
                    .contains("3 sorozat (2 munkasorozat, 1 bemelegítő)")
                    .contains("volumen 1000 kg", "munkasorozatok volumene 900 kg");
        }
    }

    @Test
    void testGetGoal_shouldSeparateRawChangesAndTrendWindows_whenRecentWeightRises() {
        UUID owner = userPopulator.createUser().getId();
        goalPopulator.createGoalFull(owner, LocalDate.now().minusDays(12), LocalDate.now().plusWeeks(6),
                null, 4, "06:30", "22:30");
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(25), new BigDecimal("90"));
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(7), new BigDecimal("83"));
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(1), new BigDecimal("85.2"));
        weightLogPopulator.createWeightLog(owner, LocalDate.now(), new BigDecimal("85.6"));

        String out = goalTools.getGoal("progress", ctx(owner));

        assertThat(out).contains("Nyers mérések", LocalDate.now() + ": 85,6 kg",
                LocalDate.now().minusDays(1) + ": 85,2 kg", "0,4 kg", "teljes mérési időszak",
                "28 nap", "nem napi változás", "adatellátottság", "Friss nyers irány", "2,6 kg");
    }

    @Test
    void testGetTrainingLog_shouldRenderInstanceLinesWithVolume_whenScopeGym() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), "Pull A", "pull", 0, "planned");
        WorkoutSessionEntity instance = trainPopulator.createWorkoutInstance(
                owner, template, LocalDate.now().minusDays(2), "completed");
        ExerciseEntity ex = trainPopulator.createExercise(owner, instance.getId(), "Húzódzkodás", 0);
        trainPopulator.createLoggedSet(owner, ex.getId(), instance.getId(), 0, "80", 8, 2, Instant.now());
        trainPopulator.createLoggedSet(owner, ex.getId(), instance.getId(), 1, "80", 6, 1, Instant.now());

        String out = trainTools.getTrainingLog("gym", 7, ctx(owner));

        assertThat(out).startsWith("Gym-edzések (utolsó 7 nap):")
                .contains(LocalDate.now().minusDays(2) + ": Pull A (pull) — 2 sorozat (2 munkasorozat, 0 bemelegítő), volumen 1120 kg")
                .contains("Húzódzkodás", "80 kg × 8", "RIR 2", "80 kg × 6", "RIR 1");
        assertThat(audit.toRefsEnvelope().refs())
                .contains(new RefsEnvelope.Ref("Workout", LocalDate.now().minusDays(2).toString()));
    }

    /**
     * The just-in-time layer (mezo-d20.13): the context snapshot carries a CLIPPED copy of the
     * closing note on every turn, but this tool — the surface a "hogy ment kedden?" question lands
     * on — gets the whole sentence, unabridged.
     */
    @Test
    void testGetTrainingLog_shouldRenderTheWholeClosingNote_whenScopeGym() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), "Pull A", "pull", 0, "planned");
        String note = "Öt órát aludtam, mégis vitt a lendület. " + "A húzódzkodás az utolsó szettnél fogyott el. ".repeat(6);
        trainPopulator.createWorkoutInstance(owner, template, LocalDate.now().minusDays(1), "completed", note);
        trainPopulator.createWorkoutInstance(owner, template, LocalDate.now(), "completed", "  ");

        String out = trainTools.getTrainingLog("gym", 7, ctx(owner));

        assertThat(out).contains("jegyzet: \"" + note.strip() + '"');
        // ADR 0010: a blank note renders no line at all — never a placeholder for silence.
        assertThat(out.lines().filter(l -> l.contains("jegyzet:")).count()).isEqualTo(1);
    }

    @Test
    void testGetTrainingLog_shouldRenderNincsAdat_whenScopeGymAndWindowEmpty() {
        assertThat(trainTools.getTrainingLog(null, null, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Gym-edzések (utolsó 7 nap): nincs adat");
    }

    @Test
    void testGetTrainingLog_shouldRenderSportLines_whenScopeSport() {
        UUID owner = userPopulator.createUser().getId();
        trainPopulator.createSportSession(owner, LocalDate.now().minusDays(1), "volleyball", 5, null, "6.5");

        String out = trainTools.getTrainingLog("sport", 7, ctx(owner));

        assertThat(out).startsWith("Sportalkalmak (utolsó 7 nap):")
                .contains(LocalDate.now().minusDays(1) + ": röplabda 60 perc, intenzitás 6,5/10, 5 szett");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Sport", LocalDate.now().minusDays(1).toString()));
    }

    @Test
    void testGetTrainingLog_shouldRenderNincsAdat_whenScopeSportAndWindowEmpty() {
        assertThat(trainTools.getTrainingLog("sport", 7, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Sportalkalmak (utolsó 7 nap): nincs adat");
    }

    @Test
    void testGetTrainingLog_shouldRenderRunLines_whenScopeRun() {
        UUID owner = userPopulator.createUser().getId();
        RunningBlockEntity block = runningPopulator.createBlock(owner, "Futás blokk", "active");
        runningPopulator.createRunLog(owner, block.getId(), 2, "int1",
                LocalDate.now().minusDays(3), 6, 7, null, null, 35);

        String out = trainTools.getTrainingLog("run", 7, ctx(owner));

        assertThat(out).startsWith("Futások (utolsó 7 nap):")
                .contains(LocalDate.now().minusDays(3) + ": 2. hét int1 — 6 kör, RPE 7, 35 perc");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Run", LocalDate.now().minusDays(3).toString()));
    }

    /** A run logged on the phone is a sport_session (sport=running), not a block log: "futottam?" must find both. */
    @Test
    void testGetTrainingLog_shouldIncludeRunsLoggedAsSport_whenScopeRun() {
        UUID owner = userPopulator.createUser().getId();
        RunningBlockEntity block = runningPopulator.createBlock(owner, "Futás blokk", "active");
        runningPopulator.createRunLog(owner, block.getId(), 2, "int1",
                LocalDate.now().minusDays(3), 6, 7, null, null, 35);
        trainPopulator.createSportSession(owner, LocalDate.now().minusDays(1), "running", null, null, "5.5");
        trainPopulator.createSportSession(owner, LocalDate.now().minusDays(5), "running", null, null, "4.5");
        trainPopulator.createSportSession(owner, LocalDate.now().minusDays(2), "volleyball", 5, null, "6.5");
        trainPopulator.createSportSession(userPopulator.createUser().getId(), LocalDate.now().minusDays(4),
                "running", null, null, "5.5");

        String out = trainTools.getTrainingLog("run", 7, ctx(owner));

        assertThat(out).startsWith("Futások (utolsó 7 nap): 3 alkalom")
                .containsSubsequence(LocalDate.now().minusDays(1) + ": futás 60 perc, RPE 5.5",
                        LocalDate.now().minusDays(3) + ": 2. hét int1 — 6 kör, RPE 7, 35 perc",
                        LocalDate.now().minusDays(5) + ": futás 60 perc, RPE 4.5") // newest first across both logs
                .doesNotContain("volleyball").doesNotContain(LocalDate.now().minusDays(4).toString());
        assertThat(audit.toRefsEnvelope().refs()).containsExactlyInAnyOrder(
                new RefsEnvelope.Ref("Sport", LocalDate.now().minusDays(1).toString()),
                new RefsEnvelope.Ref("Run", LocalDate.now().minusDays(3).toString()),
                new RefsEnvelope.Ref("Sport", LocalDate.now().minusDays(5).toString()));
    }

    /** The same run shows in both scopes; the sport list must say so, or a "how many trainings" sum counts it twice. */
    @Test
    void testGetTrainingLog_shouldWarnAboutDoubleCounting_whenScopeSportHoldsARun() {
        UUID owner = userPopulator.createUser().getId();
        trainPopulator.createSportSession(owner, LocalDate.now().minusDays(1), "running", null, null, "5.5");

        assertThat(trainTools.getTrainingLog("sport", 7, ctx(owner)))
                .contains(LocalDate.now().minusDays(1) + ": futás 60 perc").contains("ne számold kétszer");
    }

    @Test
    void testGetTrainingLog_shouldRenderNincsAdat_whenScopeRunAndWindowEmpty() {
        assertThat(trainTools.getTrainingLog("run", 7, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Futások (utolsó 7 nap): nincs adat");
    }

    @Test
    void testGetTrainingPlan_shouldResolvePlannedGymDayWithExercise_whenScopeToday() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        String todayLabel = WorkoutService.HU_DAY_LABELS.get(LocalDate.now().getDayOfWeek().getValue() - 1);
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), todayLabel, "Pull A", 0, "planned");
        trainPopulator.createExercise(owner, template.getId(), "Húzódzkodás", 0);

        String out = trainTools.getTrainingPlan("today", null, ctx(owner));

        // exact rendered exercise descriptor (name + working-sets × rep-range), not just a name
        // substring — pins ToolText.exerciseLine's null-guarded formatting (TrainPopulator default
        // exercise: workingSets=3, repMin=6, repMax=8).
        assertThat(out).startsWith("Edzésterv (ma, " + LocalDate.now() + "):")
                .contains(todayLabel).contains("Húzódzkodás 3×6-8");
        assertThat(audit.toRefsEnvelope().refs())
                .contains(new RefsEnvelope.Ref("TrainingPlan", LocalDate.now().toString()));
    }

    @Test
    void testGetTrainingPlan_shouldSayPaused_whenTheCurrentMesoIsPaused() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "paused");
        meso.setPausedOn(LocalDate.parse("2026-11-02"));
        meso.setPausedWeek(3);
        mesocycleRepository.saveAndFlush(meso);

        String out = trainTools.getTrainingPlan("meso", null, ctx(owner));

        assertThat(out).startsWith("Mezociklus terv: Blokk").contains("SZÜNETEL 2026-11-02 óta")
                .contains("a 3. hétnél állt meg");
    }

    @Test
    void testGetTrainingPlan_shouldRenderActiveMesoStructure_whenScopeMeso() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), "Hét", "Pull A", 0, "planned");
        trainPopulator.createExercise(owner, template.getId(), "Húzódzkodás", 0);

        String out = trainTools.getTrainingPlan("meso", null, ctx(owner));

        // same exact-descriptor pin as scope=today (TrainPopulator default: workingSets=3, repMin=6, repMax=8).
        assertThat(out).startsWith("Mezociklus terv: Blokk").contains("3/6. hét")
                .contains("Hét").contains("Pull A").contains("Húzódzkodás 3×6-8");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("TrainingPlan", "Blokk"));
    }

    /** Two alternating weeks (mezo-r36n9.593): every day says its week, and the head says which one runs. */
    @Test
    void testGetTrainingPlan_shouldNameTheWeekOfEveryDay_whenTheMesoAlternates() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.activeMesoStartedWeeksAgo(owner, 1, 7,
                List.of("MEV", "MEV", "MAV", "MAV", "MRV", "MRV", "Deload"));
        lettered(owner, meso, 0, "A", "Egész test 1", "Húzódzkodás");
        lettered(owner, meso, 7, "B", "Egész test 2", "Vállnyomás");

        assertThat(trainTools.getTrainingPlan("meso", null, ctx(owner)))
                .contains("2/7. hét, váltott hetek: most a B hét megy")
                .contains("\nA hét, Hét: Egész test 1 — Húzódzkodás 3×6-8")
                .contains("\nB hét, Hét: Egész test 2 — Vállnyomás 3×6-8");
    }

    @Test
    void testGetTrainingPlan_shouldNameNoWeek_whenTheLightWeekOfAnAlternatingMesoRuns() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.activeMesoStartedWeeksAgo(owner, 6, 7,
                List.of("MEV", "MEV", "MAV", "MAV", "MRV", "MRV", "Deload"));
        lettered(owner, meso, 0, "A", "Egész test 1", "Húzódzkodás");
        lettered(owner, meso, 7, "B", "Egész test 2", "Vállnyomás");

        assertThat(trainTools.getTrainingPlan("meso", null, ctx(owner)))
                .contains("7/7. hét, váltott hetek: most a könnyű hét megy, az A hét napjaival");
    }

    private void lettered(UUID owner, MesocycleEntity meso, int index, String letter, String title, String exercise) {
        WorkoutSessionEntity day = trainPopulator.createWorkoutSession(owner, meso.getId(), "Hét", title, index, "planned");
        day.setWeekVariant(letter);
        day.setWorkoutKey(UUID.randomUUID());
        workoutSessionRepository.saveAndFlush(day);
        trainPopulator.createExercise(owner, day.getId(), exercise, 0);
    }

    @Test
    void testGetTrainingPlan_shouldRenderNincsAdat_whenNoActivePlan() {
        UUID owner = userPopulator.createUser().getId();
        assertThat(trainTools.getTrainingPlan(null, null, ctx(owner)))
                .isEqualTo("Edzésterv (ma, " + LocalDate.now() + "): nincs adat");
    }

    @Test
    void testGetTrainingPlan_shouldRenderWeekWithPlannedDayAndRestDays_whenScopeWeek() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        String todayLabel = WorkoutService.HU_DAY_LABELS.get(today.getDayOfWeek().getValue() - 1);
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), todayLabel, "Pull A", 0, "planned");
        trainPopulator.createExercise(owner, template.getId(), "Húzódzkodás", 0);

        String out = trainTools.getTrainingPlan("week", null, ctx(owner));

        // the window (today..+6) covers all 7 HU weekdays exactly once: today's line resolves the
        // planned gym day, the other 6 have no matching template — genuine rest days ("pihenőnap").
        assertThat(out).startsWith("Edzésterv (" + today + " – " + today.plusDays(6) + "):")
                .contains(today + ": gym (" + todayLabel + "): Húzódzkodás 3×6-8")
                .contains("pihenőnap");
        assertThat(audit.toRefsEnvelope().refs())
                .contains(new RefsEnvelope.Ref("TrainingPlan", today + ".." + today.plusDays(6)));
    }

    @Test
    void testGetTrainingPlan_shouldResolveTomorrowGymDay_whenScopeTomorrow() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate tomorrow = LocalDate.now().plusDays(1);
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        String tomorrowLabel = WorkoutService.HU_DAY_LABELS.get(tomorrow.getDayOfWeek().getValue() - 1);
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), tomorrowLabel, "Push A", 0, "planned");
        trainPopulator.createExercise(owner, template.getId(), "Fekvenyomás", 0);

        String out = trainTools.getTrainingPlan("tomorrow", null, ctx(owner));

        assertThat(out).startsWith("Edzésterv (holnap, " + tomorrow + "):")
                .contains(tomorrowLabel).contains("Fekvenyomás 3×6-8");
        assertThat(audit.toRefsEnvelope().refs())
                .contains(new RefsEnvelope.Ref("TrainingPlan", tomorrow.toString()));
    }

    @Test
    void testGetTrainingPlan_shouldApplyLightenDelta_whenTomorrowIsAdjusted() {
        // mezo-d58h.5: dayContentLine renders "holnap" straight from the template's raw
        // workingSets — it must fold in the per-date lighten overlay itself, or the AI would
        // contradict the "lighten tomorrow" card the user just tapped.
        UUID owner = userPopulator.createUser().getId();
        LocalDate tomorrow = LocalDate.now().plusDays(1);
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        String tomorrowLabel = WorkoutService.HU_DAY_LABELS.get(tomorrow.getDayOfWeek().getValue() - 1);
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), tomorrowLabel, "Push A", 0, "planned");
        // TrainPopulator default exercise: workingSets=3, repMin=6, repMax=8.
        trainPopulator.createExercise(owner, template.getId(), "Fekvenyomás", 0);
        workoutDayAdjustmentPopulator.createAdjustment(owner, tomorrow, (short) -1);

        String out = trainTools.getTrainingPlan("tomorrow", null, ctx(owner));

        assertThat(out).contains("Fekvenyomás 2×6-8").doesNotContain("Fekvenyomás 3×6-8");
    }

    @Test
    void testGetTrainingPlan_shouldKeepTemplateCount_whenTomorrowHasNoAdjustment() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate tomorrow = LocalDate.now().plusDays(1);
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        String tomorrowLabel = WorkoutService.HU_DAY_LABELS.get(tomorrow.getDayOfWeek().getValue() - 1);
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), tomorrowLabel, "Push A", 0, "planned");
        trainPopulator.createExercise(owner, template.getId(), "Fekvenyomás", 0);
        // An adjustment exists, but for a different date — must not leak into tomorrow's line.
        workoutDayAdjustmentPopulator.createAdjustment(owner, tomorrow.plusDays(3), (short) -2);

        String out = trainTools.getTrainingPlan("tomorrow", null, ctx(owner));

        assertThat(out).contains("Fekvenyomás 3×6-8");
    }

    @Test
    void testGetTrainingPlan_shouldResolveExplicitDateParam_whenScopeDate() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate future = LocalDate.now().plusDays(10);
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        String futureLabel = WorkoutService.HU_DAY_LABELS.get(future.getDayOfWeek().getValue() - 1);
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), futureLabel, "Leg A", 0, "planned");
        trainPopulator.createExercise(owner, template.getId(), "Guggolás", 0);

        String out = trainTools.getTrainingPlan("date", future.toString(), ctx(owner));

        assertThat(out).startsWith("Edzésterv (" + future + "):")
                .contains(futureLabel).contains("Guggolás 3×6-8");
        assertThat(audit.toRefsEnvelope().refs())
                .contains(new RefsEnvelope.Ref("TrainingPlan", future.toString()));
    }

    @Test
    void testGetTrainingPlan_shouldAppendRunningTail_whenActiveRunningBlockHasSessionForResolvedDay() {
        UUID owner = userPopulator.createUser().getId();
        // sessionsPerWeek=7 covers every weekday, so today's weekday always has a prescribed
        // session regardless of the real calendar date — the ContextSnapshotAssemblerIT idiom
        // (testTrainBlock_shouldResolveTomorrowRunSession_whenActiveRunningBlockHasSessionForTomorrowWeekday).
        runningPopulator.createBlockWithSessions(owner, "Sprint blokk", "active", 4, 7);

        String out = trainTools.getTrainingPlan("today", null, ctx(owner));

        // no active meso → "pihenőnap (gym)", but the active running block's prescribed session
        // for today's weekday still appends the "; futás: …" tail.
        assertThat(out).contains("pihenőnap (gym); futás: Sprint-intervallum");
        assertThat(audit.toRefsEnvelope().refs())
                .contains(new RefsEnvelope.Ref("TrainingPlan", LocalDate.now().toString()));
    }

    @Test
    void testGetTrainingPlan_shouldOmitTheRunningTail_whenThePrescribedRunIsSkipped() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        runningPopulator.createBlockWithSessions(owner, "Sprint blokk", "active", 4, 7);
        // Kihagyás S1 (mezo-q4xt2.1, review I2): a RUN skip hides the run from the day line.
        plannedSkipPopulator.create(owner, today, PlannedSkipEntity.Kind.RUN, null, null,
            runKeyFor(today, 4), PlannedSkipEntity.Reason.TIRED);

        String out = trainTools.getTrainingPlan("today", null, ctx(owner));

        assertThat(out).contains("pihenőnap (gym)").doesNotContain("futás: Sprint-intervallum");
    }

    /** The {@code createBlockWithSessions} block's session key for {@code date}'s weekday — the
     *  week clamps from the fixed 2026-06-01 start exactly like the renderers derive it. */
    private static String runKeyFor(LocalDate date, int weeks) {
        long week = Math.clamp(java.time.temporal.ChronoUnit.DAYS.between(LocalDate.parse("2026-06-01"), date) / 7 + 1, 1, weeks);
        return "w" + week + "-s" + (date.getDayOfWeek().getValue() - 1);
    }

    @Test
    void testGetTrainingPlan_shouldAppendSportTail_whenSportSlotScheduledForResolvedDay() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        // slot day_of_week is 0=Hét..6=Vas, so today's weekday always matches — the sport slot is
        // the ONLY plan this user has (no meso, no running block): a sport evening must never
        // render as "nincs adat" (mezo-ajp).
        trainPopulator.createScheduleSlot(owner, today.getDayOfWeek().getValue() - 1, "18:00", 120, "training");

        String out = trainTools.getTrainingPlan("today", null, ctx(owner));

        assertThat(out).startsWith("Edzésterv (ma, " + today + "):")
                .contains("pihenőnap (gym); sport: volleyball 18:00 training (120 perc)")
                .doesNotContain("nincs adat");
        assertThat(audit.toRefsEnvelope().refs())
                .contains(new RefsEnvelope.Ref("TrainingPlan", today.toString()));
    }

    @Test
    void testGetTrainingPlan_shouldOmitSkippedSportSlot_whenSkippedForResolvedDate() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        int todayDow = today.getDayOfWeek().getValue() - 1; // 0=Hét..6=Vas (schedule-slot convention)
        trainPopulator.createScheduleSlot(owner, todayDow, "18:00", 120, "training");
        sportSlotSkipPopulator.createSkip(owner, todayDow, "18:00", today);

        String out = trainTools.getTrainingPlan("today", null, ctx(owner));

        // the recurring slot exists and would normally render — the skip for THIS date hides it,
        // and with no meso/running block the day is an honest rest day, never fabricated.
        assertThat(out).doesNotContain("sport: volleyball").contains("pihenőnap (gym)");
    }

    @Test
    void testGetTrainingPlan_shouldStillRenderSportSlot_whenSkipAppliesToADifferentDate() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        int todayDow = today.getDayOfWeek().getValue() - 1;
        trainPopulator.createScheduleSlot(owner, todayDow, "18:00", 120, "training");
        // a skip for a DIFFERENT dated occurrence of the same recurring slot must not hide today's.
        sportSlotSkipPopulator.createSkip(owner, todayDow, "18:00", today.minusDays(7));

        String out = trainTools.getTrainingPlan("today", null, ctx(owner));

        assertThat(out).contains("sport: volleyball 18:00 training (120 perc)");
    }

    @Test
    void testGetTrainingPlan_shouldOmitSkippedSportSlot_whenScopeWeek() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        LocalDate sportDay = today.plusDays(2);
        int sportDow = sportDay.getDayOfWeek().getValue() - 1;
        trainPopulator.createScheduleSlot(owner, sportDow, "19:30", 90, "match");
        sportSlotSkipPopulator.createSkip(owner, sportDow, "19:30", sportDay);

        String out = trainTools.getTrainingPlan("week", null, ctx(owner));

        assertThat(out).doesNotContain("sport: volleyball 19:30 match (90 perc)")
                .contains(sportDay + ": pihenőnap (gym)");
    }

    @Test
    void testGetTrainingPlan_shouldRenderGymAndSportTogether_whenBothScheduledForToday() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        String todayLabel = WorkoutService.HU_DAY_LABELS.get(today.getDayOfWeek().getValue() - 1);
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), todayLabel, "Full Body", 0, "planned");
        trainPopulator.createExercise(owner, template.getId(), "Guggolás", 0);
        trainPopulator.createScheduleSlot(owner, today.getDayOfWeek().getValue() - 1, "18:00", 120, "training");

        String out = trainTools.getTrainingPlan("today", null, ctx(owner));

        // the reported chat's exact shape: a Full Body gym day AND an 18:00 sport session — the
        // model must see both from one call, never only the gym half.
        assertThat(out).contains("gym (" + todayLabel + "): Guggolás 3×6-8")
                .contains("sport: volleyball 18:00 training (120 perc)");
    }

    @Test
    void testGetTrainingPlan_shouldRenderSportOnItsWeekday_whenScopeWeek() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        LocalDate sportDay = today.plusDays(2);
        trainPopulator.createScheduleSlot(owner, sportDay.getDayOfWeek().getValue() - 1, "19:30", 90, "match");

        String out = trainTools.getTrainingPlan("week", null, ctx(owner));

        // the week walk resolves each of the 7 dates on its own weekday — the slot lands on
        // exactly its day, and the other days stay honest rest days.
        assertThat(out).startsWith("Edzésterv (" + today + " – " + today.plusDays(6) + "):")
                .contains(sportDay + ": pihenőnap (gym); sport: volleyball 19:30 match (90 perc)");
    }

    /**
     * mezo-4qu: the tool and the chat snapshot can both land in the SAME prompt, so a day may never
     * render differently in the two. The zero-exercise template day is the shape that used to make
     * them contradict each other outright ("gym: pihenőnap" vs "gym (Push)").
     */
    @Test
    void testDayRender_shouldAgreeWithTheSnapshot_whenTemplateDayHasNoExercises() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        String todayLabel = WorkoutService.HU_DAY_LABELS.get(today.getDayOfWeek().getValue() - 1);
        // the meso wizard's live shape: every weekday is a template row, rest days carry zero
        // exercises (mezo-650a) — a "Rest" row for TODAY is the divergence trigger.
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Hipertrófia blokk", "active");
        trainPopulator.createWorkoutSession(owner, meso.getId(), todayLabel, "Rest", 0, "planned");

        String toolOut = trainTools.getTrainingPlan("today", null, ctx(owner));
        String snapshot = contextSnapshotAssembler.render(AiFeature.CHAT, owner, today, OpenAreas.ALL);

        // one gym rendering, one rest criterion: neither side may call this day a gym day
        assertThat(toolOut).contains("pihenőnap (gym)").doesNotContain("gym (");
        assertThat(snapshot).contains("mára nincs gym-edzés a tervben").doesNotContain("Terv: edzés");
    }

    /** The gym-day counterpart of the rest-day pin above — same label, same shape, both renderers. */
    @Test
    void testDayRender_shouldAgreeWithTheSnapshot_whenTemplateDayHasExercises() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        String todayLabel = WorkoutService.HU_DAY_LABELS.get(today.getDayOfWeek().getValue() - 1);
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Hipertrófia blokk", "active");
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), todayLabel, "Push", 0, "planned");
        trainPopulator.createExercise(owner, template.getId(), "Fekvenyomás", 0);

        String toolOut = trainTools.getTrainingPlan("today", null, ctx(owner));
        String snapshot = contextSnapshotAssembler.render(AiFeature.CHAT, owner, today, OpenAreas.ALL);

        assertThat(toolOut).contains("gym (" + todayLabel + "): Fekvenyomás 3×6-8");
        assertThat(snapshot).contains("Terv: edzés, " + todayLabel, "Fekvenyomás 3 sorozat, 6–8 ismétlés")
            .doesNotContain("mára nincs gym-edzés");
    }

    @Test
    void testGetExerciseRecords_shouldRenderNincsAdat_whenNoLoggedSets() {
        assertThat(trainTools.getExerciseRecords(null, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Egyéni csúcsok (PR): nincs adat");
    }

    @Test
    void testGetExerciseRecords_shouldRenderTopRecordsWithComputedE1rm_whenNoExerciseArg() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), "Push A", "push", 0, "planned");
        WorkoutSessionEntity instance = trainPopulator.createWorkoutInstance(
                owner, template, LocalDate.now().minusDays(1), "completed");
        ExerciseEntity ex = trainPopulator.createExercise(owner, instance.getId(), "Fekvenyomás", 0);
        trainPopulator.createLoggedSet(owner, ex.getId(), instance.getId(), 0, "100", 5, 1, Instant.now());
        trainPopulator.createLoggedSet(owner, ex.getId(), instance.getId(), 1, "90", 8, 2, Instant.now());

        String out = trainTools.getExerciseRecords(null, ctx(owner));

        // Epley e1RM: 100×(30+5)/30 = 116.7, which beats 90×(30+8)/30 = 114.0 — pins the REAL
        // computed record (ExerciseRecordService aggregation), not just the exercise name.
        assertThat(out).startsWith("Egyéni csúcsok (PR), legjobb becsült 1RM szerint:")
                .contains("Fekvenyomás: e1RM 116.7 kg (legjobb szett: 100 kg × 5 (" + LocalDate.now() + "))");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("ExerciseRecord", "Fekvenyomás"));
    }

    @Test
    void testGetExerciseRecords_shouldRenderDetailWithE1rmAndBestSet_whenExerciseNameGivenCaseInsensitive() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), "Push A", "push", 0, "planned");
        WorkoutSessionEntity instance = trainPopulator.createWorkoutInstance(
                owner, template, LocalDate.now().minusDays(1), "completed");
        ExerciseEntity ex = trainPopulator.createExercise(owner, instance.getId(), "Fekvenyomás", 0);
        trainPopulator.createLoggedSet(owner, ex.getId(), instance.getId(), 0, "100", 5, 1, Instant.now());

        String out = trainTools.getExerciseRecords("FEKVENYOMÁS", ctx(owner)); // case-insensitive contains

        assertThat(out).startsWith("Fekvenyomás — PR:")
                .contains("legjobb szett: 100 kg × 5 (" + LocalDate.now() + ")")
                .contains("e1RM: 116.7 kg (100 kg × 5 (" + LocalDate.now() + "))");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("ExerciseRecord", "Fekvenyomás"));
    }

    @Test
    void testGetExerciseRecords_shouldRenderNincsAdat_whenNameGivenButNoMatch() {
        UUID owner = userPopulator.createUser().getId();
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), "Push A", "push", 0, "planned");
        WorkoutSessionEntity instance = trainPopulator.createWorkoutInstance(
                owner, template, LocalDate.now().minusDays(1), "completed");
        ExerciseEntity ex = trainPopulator.createExercise(owner, instance.getId(), "Fekvenyomás", 0);
        trainPopulator.createLoggedSet(owner, ex.getId(), instance.getId(), 0, "100", 5, 1, Instant.now());

        assertThat(trainTools.getExerciseRecords("Guggolás", ctx(owner)))
                .isEqualTo("Egyéni csúcsok (PR) — \"Guggolás\": nincs adat");
    }

    @Test
    void testGetFuelLog_shouldKeepEachDaysWaterAndTargets_whenWindowCrossesGoalSegments() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        GoalPrescriptionJson prescription = new GoalPrescriptionJson(null, "formula",
                List.of(new GoalPrescriptionJson.Segment(1, 1, "első", 2100, 160, 230, 60,
                                null, null, null, null, null, null, null),
                        new GoalPrescriptionJson.Segment(2, 6, "második", 2400, 180, 270, 70,
                                null, null, null, null, null, null, null)), null, null);
        goalPopulator.createGoalFull(owner, today.minusDays(7), today.plusWeeks(5),
                prescription, 4, "06:30", "22:30");
        waterLogPopulator.createWaterLog(owner, today.minusDays(1), 900);
        waterLogPopulator.createWaterLog(owner, today, 1800);

        String out = fuelTools.getFuelLog("day", today.toString(), 2, ctx(owner));

        assertThat(out).contains(today.minusDays(1) + ": 0/2100 kcal, F 0/160 g; 0 étkezés; CH 0/230 g, ZS 0/60 g")
                .contains(today + ": 0/2400 kcal, F 0/180 g; 0 étkezés; CH 0/270 g, ZS 0/70 g")
                .contains("Víz (" + today.minusDays(1) + "): 900/4000 ml")
                .contains("Víz (" + today + "): 1800/4000 ml");
    }

    /** The owner asks "mikor ettem": the tool must show his Budapest clock, not the stored UTC instant. */
    @Test
    void testGetFuelLog_shouldShowTheMealTimeOnTheOwnersClock_whenStoredAsUtcInstant() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate day = LocalDate.of(2026, 7, 8);
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Csirkemell", day.plusDays(5));
        mealPopulator.createPantryMeal(owner, item, day, Instant.parse("2026-07-08T10:30:00Z")); // 12:30 Budapest

        String out = fuelTools.getFuelLog("day", day.toString(), 1, ctx(owner));

        assertThat(out).contains("idő: 2026-07-08T12:30+02:00").doesNotContain("10:30");
    }

    /** A dose taken at 00:30 Budapest belongs to that day, though it is still the previous day in UTC. */
    @Test
    void testGetMedication_shouldDateAJustAfterMidnightDoseOnTheOwnersDay() {
        UUID owner = userPopulator.createUser().getId();
        MedicationEntity medication = medicationPopulator.createMedication(owner);
        LocalDate day = LocalDate.of(2026, 7, 8);
        medicationDosePopulator.createDoseAt(owner, medication.getId(), day,
                Instant.parse("2026-07-07T22:30:00Z"), new BigDecimal("2.5"));

        String out = medicationTools.getMedication("all", ctx(owner));

        assertThat(out).contains("Utolsó dózisok: 2026-07-08").doesNotContain("2026-07-07");
    }

    @Test
    void testGetFuelLog_shouldRenderDayRollupsWithTitlesAndWater_whenRangeDay() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Csirkemell", LocalDate.now().plusDays(5));
        mealPopulator.createPantryMeal(owner, item, LocalDate.now().minusDays(1));
        waterLogPopulator.createWaterLog(owner, LocalDate.now(), 1800);

        String out = fuelTools.getFuelLog(null, null, 3, ctx(owner));

        assertThat(out).startsWith("Napi étkezés-összesítők (utolsó 3 nap):")
                .contains(LocalDate.now().minusDays(1) + ": ")
                .contains("kcal").contains("1 étkezés (Reggeli)")
                .contains("Csirkemell", "150 g", "CH ", "ZS ", "idő:", "NOVA 1")
                .contains(LocalDate.now() + ": ").contains("0 étkezés")
                .contains("Víz (" + LocalDate.now() + "): 1800/4000 ml");
        assertThat(audit.toRefsEnvelope().refs()).containsExactly(
                new RefsEnvelope.Ref("FuelDay", LocalDate.now().minusDays(1).toString()));
    }

    @Test
    void testGetFuelLog_shouldAnchorDayWindowOnDateParam_whenDateGiven() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate anchor = LocalDate.now().minusDays(5); // the "date" param, NOT LocalDate.now()
        LocalDate afterAnchor = anchor.plusDays(2); // still in the past, but past the anchored window's end
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Csirkemell", LocalDate.now().plusDays(30));
        mealPopulator.createPantryMeal(owner, item, anchor);
        mealPopulator.createPantryMeal(owner, item, afterAnchor);
        waterLogPopulator.createWaterLog(owner, anchor, 1500);
        waterLogPopulator.createWaterLog(owner, afterAnchor, 2500);

        String out = fuelTools.getFuelLog("day", anchor.toString(), 3, ctx(owner));

        // window is [anchor-2, anchor] (days=3) — anchor's meal/water are rendered, afterAnchor's
        // are excluded entirely, proving `date` (not "today") anchors the window end.
        assertThat(out).startsWith("Napi étkezés-összesítők (utolsó 3 nap):")
                .contains(anchor + ": 165/3100 kcal, F 35/220 g; 1 étkezés (Reggeli)")
                .contains("Víz (" + anchor + "): 1500/4000 ml")
                .doesNotContain(afterAnchor.toString());
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("FuelDay", anchor.toString()));
    }

    @Test
    void testGetFuelLog_shouldDefaultRangeToDay_whenRangeUnrecognized() {
        UUID owner = userPopulator.createUser().getId();
        assertThat(fuelTools.getFuelLog("bogus", null, 1, ctx(owner)))
                .startsWith("Napi étkezés-összesítők (utolsó 1 nap):");
    }

    @Test
    void testGetFuelLog_shouldRenderWeekRollupsWithWater_whenRangeWeek() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Zabkása", LocalDate.now().plusDays(10));
        LocalDate wednesday = LocalDate.of(2026, 7, 8); // Monday-anchored week: 2026-07-06 .. 2026-07-12
        mealPopulator.createPantryMeal(owner, item, wednesday);
        waterLogPopulator.createWaterLog(owner, wednesday, 2200);

        String out = fuelTools.getFuelLog("week", wednesday.toString(), null, ctx(owner));

        // 150g logged / 100g snapshot basis => 1.5x the pantry item's per-100g macros (110 kcal / 23 g protein).
        assertThat(out).startsWith("Heti étkezés-összesítő (2026-07-06 – 2026-07-12):")
                .contains("2026-07-08: 165/3100 kcal, F 35/220 g, víz 2200/4000 ml")
                .contains("2026-07-06: 0/3100 kcal, F 0/220 g, víz 0/4000 ml")
                .contains("2026-07-12: 0/3100 kcal, F 0/220 g, víz 0/4000 ml");
        assertThat(audit.toRefsEnvelope().refs()).containsExactly(
                new RefsEnvelope.Ref("FuelDay", "2026-07-06"),
                new RefsEnvelope.Ref("FuelDay", "2026-07-07"),
                new RefsEnvelope.Ref("FuelDay", "2026-07-08"),
                new RefsEnvelope.Ref("FuelDay", "2026-07-09"),
                new RefsEnvelope.Ref("FuelDay", "2026-07-10"));
    }

    @Test
    void testGetFuelLog_shouldMarkAPeriodDayAsNotJudged_whenRangeWeek() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate wednesday = LocalDate.of(2026, 7, 8);
        recoveryPeriodPopulator.ended(owner, io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason.ILLNESS,
                wednesday, wednesday.plusDays(1));

        String out = fuelTools.getFuelLog("week", wednesday.toString(), null, ctx(owner));

        assertThat(out).contains("2026-07-08: kímélő nap (nincs értékelve)")
                .contains("2026-07-07: 0/").contains("2026-07-10: 0/");
    }

    @Test
    void testGetFuelLog_shouldCarryTheModeSentenceAndTheSkippedMeal_whenRangeDay() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        plannedSkipPopulator.create(owner, today.minusDays(1),
                io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Kind.MEAL, null, null, "dinner#1",
                io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason.NO_TIME);
        recoveryPeriodPopulator.open(owner, io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason.ILLNESS,
                today, io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity.Estimate.FEW_DAYS);

        String out = fuelTools.getFuelLog("day", today.toString(), 2, ctx(owner));

        assertThat(out).contains("kihagyott étkezés: Vacsora (nincs ideje)")
                .contains(today + ": Kímélő mód (betegség): ma nincs kalóriacél.");
    }

    @Test
    void testGetFuelLog_shouldKeepTheSkippedMeal_whenTheDayIsATravelEstimateDay() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        plannedSkipPopulator.create(owner, today,
                io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Kind.MEAL, null, null, "dinner#1",
                io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason.NO_TIME);
        recoveryPeriodPopulator.open(owner, io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason.TRAVEL,
                today, io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity.Estimate.WEEK);

        String out = fuelTools.getFuelLog("day", today.toString(), 1, ctx(owner));

        assertThat(out).contains("kihagyott étkezés: Vacsora (nincs ideje)").contains("úton van");
    }

    @Test
    void testGetProtocol_shouldRenderPerDayCoverage_whenScopeAdherenceAndProtocolActive() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity a = pantryItemPopulator.createSupplement(owner, "Kreatin");
        PantryItemEntity b = pantryItemPopulator.createSupplement(owner, "D3-vitamin");
        protocolPopulator.createProtocol(owner, 3, "active", List.of(a.getId(), b.getId()));
        supplementIntakePopulator.createIntake(owner, a.getId(), Instant.now());

        String out = fuelTools.getProtocol("adherence", 1, ctx(owner));

        assertThat(out).startsWith("Protokoll-követés (utolsó 1 nap): aktív protokoll v3, 2 elem")
                .contains(LocalDate.now() + ": 1/2")
                .contains("Összesen: 1/2 (50%)");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Protocol", "v3"));
    }

    @Test
    void testGetProtocol_shouldDefaultScopeToAdherence_whenScopeNullOrUnrecognized() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity a = pantryItemPopulator.createSupplement(owner, "Kreatin");
        protocolPopulator.createProtocol(owner, 1, "active", List.of(a.getId()));

        assertThat(fuelTools.getProtocol(null, 1, ctx(owner)))
                .startsWith("Protokoll-követés (utolsó 1 nap): aktív protokoll v1, 1 elem");
        assertThat(fuelTools.getProtocol("bogus", 1, ctx(owner)))
                .startsWith("Protokoll-követés (utolsó 1 nap): aktív protokoll v1, 1 elem");
    }

    @Test
    void testGetProtocol_shouldRenderNincsAktivProtokoll_whenScopeAdherenceAndNoneActive() {
        assertThat(fuelTools.getProtocol("adherence", 7, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Protokoll-követés: nincs aktív protokoll");
    }

    @Test
    void testGetProtocol_shouldRenderTodaysIntakesByName_whenScopeIntake() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity a = pantryItemPopulator.createSupplement(owner, "Kreatin");
        supplementIntakePopulator.createIntake(owner, a.getId(), Instant.now());

        String out = fuelTools.getProtocol("intake", null, ctx(owner));

        // SupplementIntakePopulator#createIntake sets no dose, so only the resolved item name renders.
        assertThat(out).isEqualTo("Mai bevétel (" + LocalDate.now() + "): 1 tétel\nKreatin");
        assertThat(audit.toRefsEnvelope()).isNull(); // no active protocol => no Protocol ref
    }

    @Test
    void testGetProtocol_shouldAddProtocolRef_whenScopeIntakeAndActiveProtocolExists() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity a = pantryItemPopulator.createSupplement(owner, "Kreatin");
        protocolPopulator.createProtocol(owner, 2, "active", List.of(a.getId()));
        supplementIntakePopulator.createIntake(owner, a.getId(), Instant.now());

        fuelTools.getProtocol("intake", null, ctx(owner));

        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Protocol", "v2"));
    }

    @Test
    void testGetProtocol_shouldRenderNincsAdat_whenScopeIntakeAndNoIntakesToday() {
        assertThat(fuelTools.getProtocol("intake", null, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Mai bevétel (" + LocalDate.now() + "): nincs adat");
    }

    @Test
    void testGetProtocol_shouldRenderActiveProtocolItemNames_whenScopeSupplements() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity a = pantryItemPopulator.createSupplement(owner, "Kreatin");
        PantryItemEntity b = pantryItemPopulator.createSupplement(owner, "D3-vitamin");
        protocolPopulator.createProtocol(owner, 4, "active", List.of(a.getId(), b.getId()));

        String out = fuelTools.getProtocol("supplements", null, ctx(owner));

        assertThat(out).isEqualTo("Protokoll szupplementjei (v4): 2 elem\nKreatin\nD3-vitamin");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Protocol", "v4"));
    }

    @Test
    void testGetProtocol_shouldRenderNincsAktivProtokoll_whenScopeSupplementsAndNoneActive() {
        assertThat(fuelTools.getProtocol("supplements", null, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Protokoll szupplementjei: nincs aktív protokoll");
    }

    @Test
    void testGetGoal_shouldComposeGoalTrendAndSegment_whenScopeProgressAndActiveGoalExists() {
        UUID owner = userPopulator.createUser().getId();
        GoalPrescriptionJson prescription = new GoalPrescriptionJson(null, "formula",
                List.of(new GoalPrescriptionJson.Segment(1, 6, "vágás", 2100, 160, null, null,
                        new BigDecimal("7.5"), List.of(5, 6), null, null, null, null, null)),
                null, null);
        // started 2 weeks + 1 day ago → day 15 → week 3
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(2).minusDays(1),
                LocalDate.now().plusWeeks(10), prescription, 4, "06:30", "22:30");
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(8), new BigDecimal("87.1"));
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(1), new BigDecimal("86.4"));

        String out = goalTools.getGoal("progress", ctx(owner));

        assertThat(out).startsWith("Cél: Nyári cut (fogyás), 3. hét; 84,2 → 80,0 kg")
                .contains("trendsúly most ").contains("eddig ")
                .contains("e heti recept: 2100 kcal, 160 g fehérje");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Goal", "Nyári cut"));
    }

    /**
     * mezo-a64t: this tool and the context snapshot's [Cél] block render the SAME goal figures into
     * the SAME conversation, so "83.3" from one and "83,3" from the other IS the defect. Every
     * decimal on the progress line is a quantity the model quotes back: body weight (start, target,
     * trend, and the delta) at one decimal, the weekly rates at two. Everything past the week
     * ordinal is asserted free of "." — the dates on it are ISO, so a "." there can only be a
     * mis-rendered figure, and one missed call site is all it takes.
     */
    @Test
    void testGetGoal_shouldRenderEveryFigureWithHungarianDecimals_whenScopeProgress() {
        UUID owner = userPopulator.createUser().getId();
        GoalPrescriptionJson prescription = new GoalPrescriptionJson(null, "formula",
                List.of(new GoalPrescriptionJson.Segment(1, 6, "vágás", 2100, 160, null, null,
                        new BigDecimal("7.5"), List.of(5, 6), null, null, null, null, null)),
                null, null);
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(2).minusDays(1),
                LocalDate.now().plusWeeks(10), prescription, 4, "06:30", "22:30");
        // a week of weigh-ins so the trend has a defined slope, ending at gram precision
        for (int i = 7; i >= 1; i--) {
            weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(i),
                    new BigDecimal("87.10").subtract(
                            new BigDecimal("0.09").multiply(BigDecimal.valueOf(7 - i))));
        }
        weightLogPopulator.createWeightLog(owner, LocalDate.now(), new BigDecimal("86.437"));

        String out = goalTools.getGoal("progress", ctx(owner));

        assertThat(out).startsWith("Cél: Nyári cut (fogyás), 3. hét; 84,2 → 80,0 kg");
        // every figure lives after the week ordinal, and the "3." ordinal is the one legitimate
        // period on this line — so past it a "." can only be a mis-rendered number (the dates are
        // ISO, with dashes). One missed call site is all this defect ever needed.
        assertThat(out.substring(out.indexOf("hét; "))).doesNotContain(".");
        assertThat(out).matches("(?s).*trendsúly most \\d+,\\d kg.*")
                .matches("(?s).*\\(eddig -?\\d+,\\d kg\\).*")
                .matches("(?s).*tényleges ütem -?\\d+,\\d{2} kg/hét.*")
                // createGoalFull's rateTargetPctPerWeek is 0.70 — a rate, so two decimals
                .contains("terv-ütem 0,70%/hét");
    }

    /**
     * mezo-padz: {@code GoalEntity.trajectory} stores the raw {@code cut|bulk|maintain}, and this
     * tool emitted it verbatim — the same gap the context snapshot had, in the same conversation,
     * so the model invented its own Hungarian for it. {@code maintain} is RECOMP on the repo
     * owner's definition (hold weight, gain strength and muscle); a bare "súlytartás" reads as "do
     * nothing", the opposite of the prescription. The populator's maintain goal has no target
     * weight, which also pins huNum's "?" for a null figure.
     */
    @Test
    void testGetGoal_shouldRenderTheTrajectoryInHungarian_whenScopeProgressAndMaintainGoal() {
        UUID owner = userPopulator.createUser().getId();
        goalPopulator.createGoal(owner, "maintain", "active");

        String out = goalTools.getGoal("progress", ctx(owner));

        assertThat(out).startsWith("Cél: Nyári cut (súlytartás (recomp: testsúly tartása mellett "
                + "erő- és izomgyarapodás, hízás nélkül)), ");
        assertThat(out).contains("84,2 → ? kg").doesNotContain("(maintain)");
    }

    /** The tool and the snapshot must render one trajectory ONE way — asserted as an identity
     *  against the shared translator, not as a second copy of the Hungarian wording. */
    @Test
    void testGetGoal_shouldRenderTheTrajectoryTheSameWayAsToolText_whenScopeProgressAndCutGoal() {
        UUID owner = userPopulator.createUser().getId();
        goalPopulator.createGoal(owner, "cut", "active");

        String out = goalTools.getGoal("progress", ctx(owner));

        assertThat(out).startsWith("Cél: Nyári cut (" + ToolText.huTrajectory("cut") + "), ");
        assertThat(out).doesNotContain("(cut),");
    }

    @Test
    void testGetGoal_shouldDefaultScopeToProgress_whenScopeNullAndNoActiveGoal() {
        assertThat(goalTools.getGoal(null, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Cél: nincs aktív cél");
    }

    @Test
    void testGetGoal_shouldRenderNincsAktivCel_whenNoneAndScopeProgress() {
        assertThat(goalTools.getGoal("progress", ctx(userPopulator.createUser().getId())))
                .isEqualTo("Cél: nincs aktív cél");
    }

    @Test
    void testGetGoal_shouldRenderSegmentedRecept_whenScopeReceptAndPrescriptionExists() {
        UUID owner = userPopulator.createUser().getId();
        GoalPrescriptionJson prescription = new GoalPrescriptionJson(null, "formula",
                List.of(new GoalPrescriptionJson.Segment(1, 6, "vágás", 2100, 160, null, null,
                        new BigDecimal("7.5"), List.of(5, 6), new BigDecimal("-0.5"), -500,
                        null, null, "kalóriahiány a cut elején")),
                null, null);
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(1), LocalDate.now().plusWeeks(10),
                prescription, 4, "06:30", "22:30");

        String out = goalTools.getGoal("recept", ctx(owner));

        assertThat(out).startsWith("Cél receptje: Nyári cut (formula)")
                .contains("1-6. hét: 2100 kcal, 160 g fehérje")
                .contains("alvás 7,5 h").contains("pihenőnapok: 5, 6")
                .contains("ütem -0,50 kg/hét").contains("kalóriahiány a cut elején");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Goal", "Nyári cut"));
    }

    @Test
    void testGetGoal_shouldRenderMegNincsKiertekelve_whenScopeReceptAndPrescriptionNull() {
        UUID owner = userPopulator.createUser().getId();
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(1), LocalDate.now().plusWeeks(10),
                null, null, null, null);

        assertThat(goalTools.getGoal("recept", ctx(owner)))
                .isEqualTo("Cél receptje: Nyári cut: még nincs kiértékelve");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Goal", "Nyári cut"));
    }

    @Test
    void testGetGoal_shouldSkipBasisLine_whenScopeReceptAndBasisNull() {
        UUID owner = userPopulator.createUser().getId();
        GoalPrescriptionJson prescription = new GoalPrescriptionJson(null, null,
                List.of(new GoalPrescriptionJson.Segment(1, 6, "vágás", 2100, 160, null, null,
                        new BigDecimal("7.5"), List.of(5, 6), null, null, null, null, null)),
                null, null);
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(1), LocalDate.now().plusWeeks(10),
                prescription, null, null, null);

        String out = goalTools.getGoal("recept", ctx(owner));

        // basis()==null -> no "(...)" after the title; the segment line still renders in full.
        assertThat(out).isEqualTo(
                "Cél receptje: Nyári cut\n1-6. hét: 2100 kcal, 160 g fehérje, alvás 7,5 h, pihenőnapok: 5, 6")
                .doesNotContain("(");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Goal", "Nyári cut"));
    }

    @Test
    void testGetGoal_shouldRenderStrengthAndMuscleGuardStatus_whenScopeGuardsAndActive() {
        UUID owner = userPopulator.createUser().getId();
        GoalPrescriptionJson.GuardStatus guardStatus = new GoalPrescriptionJson.GuardStatus(
                new GoalPrescriptionJson.GuardStatus.Strength(true, new BigDecimal("-3.2"), true,
                        List.of("e1RM esik 2 hete")),
                new GoalPrescriptionJson.GuardStatus.Muscle(true, 10, List.of("láb"), true, true,
                        List.of("fehérje rendben")));
        GoalPrescriptionJson prescription = new GoalPrescriptionJson(null, "formula", List.of(), guardStatus, null);
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(1), LocalDate.now().plusWeeks(10),
                prescription, null, null, null);

        String out = goalTools.getGoal("guards", ctx(owner));

        assertThat(out).startsWith("Cél korlátai: Nyári cut")
                .contains("Erő: e1RM trend -3.2%, megsértve: igen").contains("e1RM esik 2 hete")
                .contains("Izom: heti minimum 10 szett/izomcsoport, elmaradó: láb").contains("fehérje rendben");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Goal", "Nyári cut"));
    }

    @Test
    void testGetGoal_shouldRenderMegNincsKiertekelve_whenScopeGuardsAndPrescriptionNull() {
        UUID owner = userPopulator.createUser().getId();
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(1), LocalDate.now().plusWeeks(10),
                null, null, null, null);

        assertThat(goalTools.getGoal("guards", ctx(owner)))
                .isEqualTo("Cél korlátai: Nyári cut: még nincs kiértékelve");
    }

    @Test
    void testGetGoal_shouldRenderNincsAktivKorlat_whenScopeGuardsAndNeitherGuardActive() {
        UUID owner = userPopulator.createUser().getId();
        GoalPrescriptionJson.GuardStatus guardStatus = new GoalPrescriptionJson.GuardStatus(
                new GoalPrescriptionJson.GuardStatus.Strength(false, null, null, null),
                new GoalPrescriptionJson.GuardStatus.Muscle(false, null, null, null, null, null));
        GoalPrescriptionJson prescription = new GoalPrescriptionJson(null, "formula", List.of(), guardStatus, null);
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(1), LocalDate.now().plusWeeks(10),
                prescription, null, null, null);

        // non-null GuardStatus but both strength.active and muscle.active are false -> the "any"
        // branch never flips true, so neither guard line renders — just the honest fallback.
        assertThat(goalTools.getGoal("guards", ctx(owner)))
                .isEqualTo("Cél korlátai: Nyári cut: nincs aktív korlát");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Goal", "Nyári cut"));
    }

    @Test
    void testGetGoal_shouldRenderFeasibilityVerdictAndNotes_whenScopeFeasibility() {
        UUID owner = userPopulator.createUser().getId();
        GoalPrescriptionJson.Feasibility feasibility = new GoalPrescriptionJson.Feasibility(
                "feasible-with-warnings", List.of("az ütem a felső határon van"));
        GoalPrescriptionJson prescription = new GoalPrescriptionJson(null, "formula", List.of(), null, feasibility);
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(1), LocalDate.now().plusWeeks(10),
                prescription, null, null, null);

        String out = goalTools.getGoal("feasibility", ctx(owner));

        assertThat(out).isEqualTo(
                "Cél reálissága: Nyári cut: feasible-with-warnings\naz ütem a felső határon van");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Goal", "Nyári cut"));
    }

    @Test
    void testGetGoal_shouldRenderMegNincsKiertekelve_whenScopeFeasibilityAndPrescriptionNull() {
        UUID owner = userPopulator.createUser().getId();
        goalPopulator.createGoalFull(owner, LocalDate.now().minusWeeks(1), LocalDate.now().plusWeeks(10),
                null, null, null, null);

        assertThat(goalTools.getGoal("feasibility", ctx(owner)))
                .isEqualTo("Cél reálissága: Nyári cut: még nincs kiértékelve");
    }

    @Test
    void testGetGoal_shouldRenderLinksAndTailGap_whenScopeTimeline() {
        UUID owner = userPopulator.createUser().getId();
        GoalEntity goal = goalPopulator.createGoal(owner, "cut", "active"); // 8-week window
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Blokk", "active");
        goalPlanLinkPopulator.createLink(owner, goal.getId(), "mesocycle", meso.getId(), 1, 6);

        String out = goalTools.getGoal("timeline", ctx(owner));

        assertThat(out).startsWith("Cél idővonala: Nyári cut (8 hét)")
                .contains("1-6. hét: mesocycle — Blokk")
                .contains("Lefedetlen hetek: 7-8. hét");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Goal", "Nyári cut"));
    }

    @Test
    void testGetMedication_shouldRenderCyclePhaseAndDoses_whenScopeCycleAndDoseAnchored() {
        UUID owner = userPopulator.createUser().getId();
        MedicationEntity med = medicationPopulator.createMedication(owner);
        // seed and render both anchor on MedicationCycleService.MEDICATION_ZONE (mezo-8h2s) — the
        // only residual race is a midnight flip between this seed and the render call below,
        // microseconds wide, acceptable.
        LocalDate seedDay = LocalDate.now(MedicationCycleService.MEDICATION_ZONE).minusDays(3);
        medicationDosePopulator.createDose(owner, med.getId(), seedDay, new BigDecimal("4"));

        String out = medicationTools.getMedication("cycle", ctx(owner));

        assertThat(out).startsWith("Gyógyszer-ciklus: Teszt gyógyszer — 4. nap (Stabil)")
                .contains("utolsó dózis: " + seedDay + " (4 mg)")
                .contains("következő esedékes: " + seedDay.plusDays(7));
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Medication", "Teszt gyógyszer"));
    }

    @Test
    void testGetMedication_shouldRenderHonestZero_whenScopeCycleAndNoDose() {
        UUID owner = userPopulator.createUser().getId();
        medicationPopulator.createMedication(owner);
        assertThat(medicationTools.getMedication("cycle", ctx(owner)))
                .isEqualTo("Gyógyszer-ciklus: Teszt gyógyszer — nincs rögzített dózis");
    }

    @Test
    void testGetMedication_shouldDefaultToCycle_whenScopeOmitted() {
        UUID owner = userPopulator.createUser().getId();
        medicationPopulator.createMedication(owner);
        assertThat(medicationTools.getMedication(null, ctx(owner)))
                .isEqualTo("Gyógyszer-ciklus: Teszt gyógyszer — nincs rögzített dózis");
    }

    @Test
    void testGetMedication_shouldRenderGeneralOverview_whenScopeAll() {
        UUID owner = userPopulator.createUser().getId();
        MedicationEntity med = medicationPopulator.createMedication(owner);
        // seed and render both anchor on MedicationCycleService.MEDICATION_ZONE (mezo-8h2s) — the
        // only residual race is a midnight flip between this seed and the render call below,
        // microseconds wide, acceptable.
        LocalDate seedDay = LocalDate.now(MedicationCycleService.MEDICATION_ZONE).minusDays(3);
        medicationDosePopulator.createDose(owner, med.getId(), seedDay, new BigDecimal("4"));

        String out = medicationTools.getMedication("all", ctx(owner));

        assertThat(out).startsWith("Gyógyszer: Teszt gyógyszer (teszthatoanyag) — weekly, 6 mg")
                .contains("ciklus: 4. nap (Stabil)")
                .contains("Utolsó dózisok: " + seedDay + ": 4 mg");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Medication", "Teszt gyógyszer"));
    }

    @Test
    void testGetMedication_shouldRenderRegimenWithoutCycleLine_whenScopeAllAndNoDose() {
        UUID owner = userPopulator.createUser().getId();
        medicationPopulator.createMedication(owner);

        String out = medicationTools.getMedication("all", ctx(owner));

        assertThat(out).startsWith("Gyógyszer: Teszt gyógyszer (teszthatoanyag) — weekly, 6 mg");
    }

    @Test
    void testGetMedication_shouldRenderNoData_whenScopeAllAndNoActiveMedication() {
        UUID owner = userPopulator.createUser().getId();
        assertThat(medicationTools.getMedication("all", ctx(owner)))
                .isEqualTo("Gyógyszer: nincs adat");
    }

    @Test
    void testGetRecipes_shouldListNameMacrosAndFitScore_whenNoFilter() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Túró alap", LocalDate.now().plusDays(30));
        recipePopulator.createRecipe(owner, item.getId());

        String out = fuelTools.getRecipes(null, ctx(owner));

        // "Túrós tál" (breakfast, 2 lines: Méz 20g + Túró 250g @ snapshot kcal110/p13/c4/f4.5 per 100g)
        // rolls up to a PINNED whole-recipe macro total (297 kcal, 36 g protein) — real computed
        // content, not just the recipe-name substring.
        assertThat(out).startsWith("Receptek:")
                .contains("Túrós tál (breakfast): 297 kcal, 36 g fehérje")
                .contains("illeszkedés");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Recipe", "Túrós tál"));
    }

    @Test
    void testGetRecipes_shouldRenderDetailWithIngredients_whenFilterMatchesSingleRecipeByTag() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Túró alap", LocalDate.now().plusDays(30));
        recipePopulator.createRecipe(owner, item.getId()); // tags: [magas-fehérje, gyors]

        String out = fuelTools.getRecipes("gyors", ctx(owner)); // tag substring, case-insensitive

        assertThat(out).startsWith("Túrós tál (breakfast): 297 kcal, 36 g fehérje, 11 g szénhidrát, 12 g zsír")
                .contains("Összetevők: ").contains("Túró 250g").contains("Méz 20g");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Recipe", "Túrós tál"));
    }

    @Test
    void testGetRecipes_shouldRenderNincsAdat_whenNoRecipes() {
        assertThat(fuelTools.getRecipes(null, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Receptek: nincs adat");
    }

    @Test
    void testGetRecipes_shouldMatchRecipeName_whenFilterIsTheName() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Túró alap", LocalDate.now().plusDays(30));
        recipePopulator.createRecipe(owner, item.getId()); // "Túrós tál"

        // The name was deliberately excluded from the filter before mezo-sxe, so asking for a
        // recipe BY NAME — the most natural way to ask — always returned "nincs adat".
        assertThat(fuelTools.getRecipes("túrós tál", ctx(owner)))
                .startsWith("Túrós tál (breakfast):").contains("Összetevők: ");
    }

    @Test
    void testGetRecipes_shouldMatchTokensInAnyOrderAndWithoutAccents_whenFilterIsMultiWord() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Túró alap", LocalDate.now().plusDays(30));
        recipePopulator.createRecipe(owner, item.getId()); // "Túrós tál"
        recipePopulator.createRecipe(owner, item.getId(), "Collagen Smoothie", "snack",
                List.of("turmix"), false);

        // The reported chat's exact miss: a two-word needle was matched as ONE substring, so
        // "smoothie collagen" could never find "Collagen Smoothie". Tokens now match in any order,
        // and accent-folding means the Hungarian name is findable without diacritics.
        assertThat(fuelTools.getRecipes("smoothie collagen", ctx(owner)))
                .startsWith("Collagen Smoothie (snack):");
        assertThat(fuelTools.getRecipes("turos tal", ctx(owner)))
                .startsWith("Túrós tál (breakfast):");
    }

    @Test
    void testGetRecipes_shouldMatchIngredientName_whenFilterNamesAnIngredient() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Túró alap", LocalDate.now().plusDays(30));
        recipePopulator.createRecipe(owner, item.getId()); // ingredients: Méz, Túró
        recipePopulator.createRecipe(owner, item.getId(), "Collagen Smoothie", "snack",
                List.of("turmix"), false); // ingredients: Banán, Zabpehely

        // "mit főzzek mézzel" — the ingredient names ride in the same RecipeResponse the tool
        // already holds, so they are matchable without a single extra read.
        assertThat(fuelTools.getRecipes("méz", ctx(owner)))
                .startsWith("Túrós tál (breakfast):");
    }

    @Test
    void testGetRecipes_shouldNotMatchEveryStarredRecipe_whenFilterIsAShortToken() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Túró alap", LocalDate.now().plusDays(30));
        recipePopulator.createRecipe(owner, item.getId(), "Collagen Smoothie", "snack",
                List.of("turmix"), true); // starred

        // Regression: the starred branch used to match BIDIRECTIONALLY (needle.contains(keyword)
        // || keyword.contains(needle)), so any short needle that is a substring of
        // "csillagos"/"kedvenc"/"starred" returned every starred recipe.
        assertThat(fuelTools.getRecipes("cs", ctx(owner)))
                .isEqualTo("Receptek — \"cs\": nincs adat");
        // the intended keyword still works — a whole token, not a fragment
        assertThat(fuelTools.getRecipes("kedvenc", ctx(owner)))
                .startsWith("Collagen Smoothie (snack):");
    }

    @Test
    void testGetRecipes_shouldRenderNincsAdat_whenFilterMatchesNothing() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Túró alap", LocalDate.now().plusDays(30));
        recipePopulator.createRecipe(owner, item.getId());

        assertThat(fuelTools.getRecipes("pizza", ctx(owner)))
                .isEqualTo("Receptek — \"pizza\": nincs adat");
    }

    @Test
    void testGetRecipes_shouldNameRunnerUps_whenFilterMatchesMultipleRecipesWithAClearBestScorer() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Recept alap", LocalDate.now().plusDays(30));
        // "leves" hits: A by NAME (weight 4) — the clear winner; B and C by TAG (weight 2) —
        // before mezo-280 these two were invisible once A outscored them by even 1 point, which
        // the name>ingredient/category/tag weighting makes the COMMON case, not the rare one.
        recipePopulator.createRecipe(owner, item.getId(), "Csirkés leves", "lunch", List.of("gyors"), false);
        recipePopulator.createRecipe(owner, item.getId(), "Zöldség tál", "dinner", List.of("leves"), false);
        recipePopulator.createRecipe(owner, item.getId(), "Saláta mix", "snack", List.of("leves"), false);

        String out = fuelTools.getRecipes("leves", ctx(owner));

        // the best scorer still earns the full detail render (unqualified — no partial marker,
        // this filter matches every token against A) ...
        assertThat(out).startsWith("Csirkés leves (lunch):").contains("Összetevők: ")
                // ... but the runner-ups are NAMED in a compact tail, not silently dropped.
                .contains("\nTovábbi találatok: Saláta mix, Zöldség tál");
        assertThat(audit.toRefsEnvelope().refs()).containsExactly(
                new RefsEnvelope.Ref("Recipe", "Csirkés leves"),
                new RefsEnvelope.Ref("Recipe", "Saláta mix"),
                new RefsEnvelope.Ref("Recipe", "Zöldség tál"));
    }

    @Test
    void testGetRecipes_shouldRenderPartialMatchMarkerOnDetail_whenOnlySomeTokensMatchAnyRecipe() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Recept alap", LocalDate.now().plusDays(30));
        recipePopulator.createRecipe(owner, item.getId(), "Csirkés saláta", "lunch", List.of("gyors"), false);

        // "csirkés pizza" — only the "csirkés" token hits (the name); "pizza" hits nothing at all.
        // No recipe matches EVERY token, so the partial fallback stands in; before mezo-280 this
        // rendered the full "Csirkés saláta" detail with NO marker, so the model could present it
        // as the pizza recipe the user actually asked for.
        String out = fuelTools.getRecipes("csirkés pizza", ctx(owner));

        assertThat(out).startsWith("Receptek — \"csirkés pizza\" (részleges egyezés):\nCsirkés saláta (lunch):")
                .contains("Összetevők: ");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Recipe", "Csirkés saláta"));
    }

    @Test
    void testGetRecipes_shouldRenderPartialMatchMarkerOnList_whenTiedPartialWinners() {
        UUID owner = userPopulator.createUser().getId();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Recept alap", LocalDate.now().plusDays(30));
        // Both recipes hit exactly ONE of the two tokens by NAME (tied score 4); neither hits
        // BOTH, so the partial fallback applies to a TIE this time — the list-render path of the
        // partial branch (Finding 2 explicitly requires both render paths to carry the marker).
        recipePopulator.createRecipe(owner, item.getId(), "Csirkés saláta", "lunch", List.of("gyors"), false);
        recipePopulator.createRecipe(owner, item.getId(), "Pizza wok", "dinner", List.of("gyors"), false);

        String out = fuelTools.getRecipes("csirkés pizza", ctx(owner));

        assertThat(out).startsWith("Receptek — \"csirkés pizza\" (részleges egyezés):\nCsirkés saláta (lunch):")
                .contains("Pizza wok (dinner):")
                .doesNotContain("nincs adat");
        assertThat(audit.toRefsEnvelope().refs()).containsExactly(
                new RefsEnvelope.Ref("Recipe", "Csirkés saláta"), new RefsEnvelope.Ref("Recipe", "Pizza wok"));
    }

    @Test
    void testGetPantry_shouldListFoodItemWithStockAndExpiry_whenKindFood() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate expires = LocalDate.now().plusDays(5);
        pantryItemPopulator.createFood(owner, "Csirkemell", expires);

        String out = fuelTools.getPantry("food", ctx(owner));

        // real stock content (PantryItemPopulator#createFood: stockQty=400, stockUnit=g), not just the name.
        assertThat(out).startsWith("Kamra:\nCsirkemell: 400 g, lejár " + expires);
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Pantry", "Csirkemell"));
    }

    @Test
    void testGetPantry_shouldListItemsAcrossKinds_whenNoKindGiven() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate expires = LocalDate.now().plusDays(5);
        pantryItemPopulator.createFood(owner, "Csirkemell", expires);
        pantryItemPopulator.createSupplement(owner, "Kreatin");

        String out = fuelTools.getPantry(null, ctx(owner));

        // PantryItemPopulator#createSupplement: stockQty=86, stockUnit=adag.
        assertThat(out).startsWith("Kamra:")
                .contains("Csirkemell: 400 g, lejár " + expires)
                .contains("Kreatin: 86 adag");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Pantry", "Csirkemell"), new RefsEnvelope.Ref("Pantry", "Kreatin"));
    }

    @Test
    void testGetPantry_shouldFilterStashByNonFoodKind_whenKindStim() {
        UUID owner = userPopulator.createUser().getId();
        pantryItemPopulator.createSupplement(owner, "Kreatin");
        pantryItemPopulator.createStim(owner, "Koffein");

        String out = fuelTools.getPantry("stim", ctx(owner));

        // stashTypeForKind("stim") -> "stimulant": only the stim row passes the shared-stash type
        // filter — the supplement row (same pantry.getStash() list) must be excluded, not just
        // "some item is present" but the REAL matching row's rendered stock, with the other type's
        // name absent.
        assertThat(out).startsWith("Kamra:\nKoffein: 86 adag").doesNotContain("Kreatin");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Pantry", "Koffein"));
    }

    @Test
    void testGetPantry_shouldRenderNincsAdat_whenEmpty() {
        assertThat(fuelTools.getPantry(null, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Kamra: nincs adat");
    }

    @Test
    void testGetDailyPractice_shouldComposeHabitIntentionAndRitual_whenAllSeeded() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        intentionPopulator.creed(owner, "Mindig tartsd a szavad.");
        intentionPopulator.focus(owner, today, "Reggeli edzés befejezése");
        habitPopulator.row(owner, today, "morning_pushups", HabitDayEntity.STATUS_DONE);
        ritualPopulator.closedDay(owner, today);

        String out = practiceTools.getDailyPractice(null, ctx(owner));

        assertThat(out).startsWith("Napi gyakorlat (" + today + "):")
                .doesNotContain("Küldetések").doesNotContain("Tevékenységek")
                .contains("Szokások (ma állapot szerint): reggeli 0, esti 0 tökéletes nap (30 nap); morning_pushups: 1/28")
                .contains("Szándék: hitvallás — Mindig tartsd a szavad.; mai fókusz: Reggeli edzés befejezése")
                .contains("Napzárás: zárva");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Practice", today.toString()));
    }

    @Test
    void testGetDailyPractice_shouldRenderNincsAdatAndHonestZeros_whenNothingSeeded() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();

        String out = practiceTools.getDailyPractice(null, ctx(owner));

        assertThat(out).startsWith("Napi gyakorlat (" + today + "):"
                + "\nSzokások (ma állapot szerint): reggeli 0, esti 0 tökéletes nap (30 nap)"
                + "\nSzándék: hitvallás — nincs adat; mai fókusz: nincs adat"
                + "\nNapzárás: nyitva");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Practice", today.toString()));
    }

    @Test
    void testGetDailyPractice_shouldResolveExplicitDateParam_whenDateGiven() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate past = LocalDate.now().minusDays(3);
        ritualPopulator.closedDay(owner, past);

        String out = practiceTools.getDailyPractice(past.toString(), ctx(owner));

        assertThat(out).startsWith("Napi gyakorlat (" + past + "):")
                .contains("Napzárás: zárva");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Practice", past.toString()));
    }

    @Test
    void testGetDailyPractice_shouldFallBackToToday_whenDateUnparsable() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();

        String out = practiceTools.getDailyPractice("nem-datum", ctx(owner));

        assertThat(out).startsWith("Napi gyakorlat (" + today + "):");
    }

    @Test
    void testGetInsights_shouldRenderConfirmedPatternWithMechanismAndEvidence_whenScopePatterns() {
        UUID owner = userPopulator.createUser().getId();
        patternPopulator.statistical(owner, "sleep-quality~next-day-training-rpe", PatternEntity.STATUS_CONFIRMED);

        String out = insightsTools.getInsights("patterns", ctx(owner));

        // real rendered content: title (statement) + the deterministic mechanism prose (carries
        // direction/strength) + the evidence chips (r/n) — not just a status/count placeholder.
        assertThat(out).startsWith("Minták (megerősített):")
                .contains(PatternPopulator.PLAIN_TITLE + " — A rosszabb alvás másnap")
                .contains("(r=-0.55, n=12 nap)");
        assertThat(audit.toRefsEnvelope().refs())
                .containsExactly(new RefsEnvelope.Ref("Insight", PatternPopulator.PLAIN_TITLE));
    }

    @Test
    void testGetInsights_shouldExcludeProposedMonitoringAndRejectedPatterns_whenScopePatterns() {
        UUID owner = userPopulator.createUser().getId();
        patternPopulator.statistical(owner, "pair-proposed", PatternEntity.STATUS_PROPOSED);
        patternPopulator.statistical(owner, "pair-monitoring", PatternEntity.STATUS_MONITORING);
        patternPopulator.statistical(owner, "pair-rejected", PatternEntity.STATUS_REJECTED);

        // only CONFIRMED rows are "Minták" — the inbox's proposed/monitoring/rejected states are a
        // separate L2 decision surface, not this read tool's job.
        assertThat(insightsTools.getInsights("patterns", ctx(owner)))
                .isEqualTo("Minták: " + ToolText.NO_DATA);
        assertThat(audit.toRefsEnvelope()).isNull();
    }

    @Test
    void testGetInsights_shouldRenderNincsAdat_whenScopePatternsAndNoConfirmedPatterns() {
        assertThat(insightsTools.getInsights("patterns", ctx(userPopulator.createUser().getId())))
                .isEqualTo("Minták: nincs adat");
        assertThat(audit.toRefsEnvelope()).isNull();
    }

    @Test
    void testGetInsights_shouldDefaultScopeToPatterns_whenScopeNull() {
        assertThat(insightsTools.getInsights(null, ctx(userPopulator.createUser().getId())))
                .isEqualTo("Minták: nincs adat");
    }

    @Test
    void testGetInsights_shouldRouteToCompleteSource_whenScopePredictionsOrExperiments() {
        UUID owner = userPopulator.createUser().getId();

        // scope=predictions/experiments are deliberately DEFERRED (proactive's read paths lazily
        // GENERATE on a miss — a write — and a direct import would close a new companion->proactive
        // package cycle); an honest "még nem elérhető", never fabricated data or a "nincs adat"
        // that would look like a real per-user absence.
        assertThat(insightsTools.getInsights("predictions", ctx(owner)))
                .contains("read_personal_records(source=prediction)");
        assertThat(insightsTools.getInsights("experiments", ctx(owner)))
                .contains("read_personal_records(source=experiment)");
        assertThat(audit.toRefsEnvelope()).isNull();
    }

    @Test
    void testGetLifeGoals_shouldRenderGoalPillarsAndPlans_whenActiveGoalSeeded() {
        UUID owner = userPopulator.createUser().getId();
        var goal = lifeGoalPopulator.goal(owner, "active");
        lifeGoalPopulator.sleepPillar(goal);

        String out = lifeGoalTools.getLifeGoals(ctx(owner));

        assertThat(out).contains("Kockahas").contains("Egészség").contains("Alvás").contains("keret:");
    }

    @Test
    void testGetLifeGoals_shouldSayNincsAktivEletcel_whenNoGoals() {
        UUID owner = userPopulator.createUser().getId();
        assertThat(lifeGoalTools.getLifeGoals(ctx(owner))).isEqualTo("Életcél: nincs aktív életcél");
    }
    @Test
    void testGetDailyPractice_shouldReturnReflection_whenOpenRitualHasText() {
        UUID owner = userPopulator.createUser().getId();
        ritualPopulator.openDay(owner, LocalDate.now(), "Ma fontos volt a pihenés.");
        assertThat(practiceTools.getDailyPractice(null, ctx(owner)))
                .contains("Ma fontos volt a pihenés.", "read_personal_records", "habit_day")
                .doesNotContain("daily_quest");
    }

    @Test
    void testGetFuelLog_shouldFrontloadDailyTotals_whenMealDetailsExceedEvidenceBudget() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate today = LocalDate.now();
        PantryItemEntity item = pantryItemPopulator.createFood(owner,
                "Long ingredient " + "detailed ".repeat(15), today.plusDays(5));
        for (int i = 0; i < 30; i++) {
            mealPopulator.createPantryMeal(owner, item, today.minusDays(1));
        }
        waterLogPopulator.createWaterLog(owner, today, 1800);
        String out = fuelTools.getFuelLog("day", today.toString(), 2, ctx(owner));
        assertThat(out.length()).isGreaterThan(8000);
        assertThat(out.substring(0, 8000)).contains(today + ": ", "1800/4000 ml");
    }

}
