package io.mrkuhne.mezo.feature.character;

import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.feature.goal.entity.TdeeBootstrapJson;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.repository.GoalRepository;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.PainRegion;
import io.mrkuhne.mezo.feature.companion.reflection.entity.TextSignalEntity;
import io.mrkuhne.mezo.support.populator.HabitPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.TextSignalPopulator;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.character.detector.DetectorInput;
import io.mrkuhne.mezo.feature.character.service.CharacterSignalReads;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ToolCallsEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.intention.entity.DailyIntentionEntity;
import io.mrkuhne.mezo.feature.intention.entity.IntentionFocusEntity;
import io.mrkuhne.mezo.feature.intention.repository.DailyIntentionRepository;
import io.mrkuhne.mezo.feature.intention.repository.IntentionFocusRepository;
import io.mrkuhne.mezo.feature.journal.entity.DecisionContextEnvelope;
import io.mrkuhne.mezo.feature.journal.entity.DecisionEntryEntity;
import io.mrkuhne.mezo.feature.journal.entity.GratitudeEntryEntity;
import io.mrkuhne.mezo.feature.journal.repository.DecisionEntryRepository;
import io.mrkuhne.mezo.feature.journal.repository.GratitudeEntryRepository;
import io.mrkuhne.mezo.feature.needs.entity.NeedsDayEntity;
import io.mrkuhne.mezo.feature.needs.repository.NeedsDayRepository;
import io.mrkuhne.mezo.feature.people.entity.MentionEntity;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.RunningBlockEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.MedicationDosePopulator;
import io.mrkuhne.mezo.support.populator.MedicationPopulator;
import io.mrkuhne.mezo.support.populator.MentionPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.ProtocolPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.SupplementIntakePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

/**
 * IT for the read-side widening of {@code CharacterSignalReads} (mezo-1gim.15): gym/sport/run/
 * sleep/meso slices land correctly, catch-up honesty holds the upper bound at {@code day} across
 * every new slice (incl. the 8-week trend window), and a fresh owner with no active meso reads out
 * as an honest empty/null shape rather than throwing.
 */
@ActiveProfiles("companion-fake")
class CharacterSignalReadsIT extends ApiIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 8, 26);

    @Autowired private RecoveryPeriodPopulator recoveryPeriodPopulator;
    @Autowired private GoalRepository goalRepository;
    @Autowired private CharacterSignalReads signalReads;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private RunningPopulator runningPopulator;
    @Autowired private MealPopulator mealPopulator;
    @Autowired private WaterLogPopulator waterLogPopulator;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private MedicationPopulator medicationPopulator;
    @Autowired private MedicationDosePopulator medicationDosePopulator;
    @Autowired private PantryItemPopulator pantryPopulator;
    @Autowired private ProtocolPopulator fuelPopulator;
    @Autowired private SupplementIntakePopulator supplementIntakePopulator;
    @Autowired private IntentionFocusRepository intentionFocusRepository;
    @Autowired private DailyIntentionRepository dailyIntentionRepository;
    @Autowired private DecisionEntryRepository decisionEntryRepository;
    @Autowired private NeedsDayRepository needsDayRepository;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private CheckInRepository checkInRepository;
    @Autowired private SleepLogRepository sleepLogRepository;
    @Autowired private GratitudeEntryRepository gratitudeEntryRepository;
    @Autowired private AiConversationPopulator aiConversationPopulator;
    @Autowired private AiMessagePopulator aiMessagePopulator;
    @Autowired private PersonPopulator personPopulator;
    @Autowired private MentionPopulator mentionPopulator;
    @Autowired private MentionRepository mentionRepository;
    @Autowired private AiMessageRepository aiMessageRepository;
    @Autowired private GoalPopulator goalPopulator;
    @Autowired private TextSignalPopulator textSignalPopulator;
    @Autowired private HabitPopulator habitPopulator;
    @Autowired private SleepGoalPopulator sleepGoalPopulator;

    /** Owner shared by the round-3 read-layer tests below, which reference {@code owner} bare
     *  (no local shadow) — the other tests in this file keep their own {@code UUID owner = owner();}
     *  local convention, which simply shadows this field. */
    private UUID owner;

    @BeforeEach
    void setUpSharedOwner() {
        owner = owner();
    }

    private UUID owner() {
        return databasePopulator.populateUser(ownerProperties.ownerEmail());
    }

    /** {@code @CreationTimestamp} stamps {@code created_at} at real wall-clock "now" on insert, so
     *  it is backdated to {@code date} afterwards via a plain JDBC update — the {@code saveDecision}
     *  precedent above. Needed since the round-3 review fix (minor) added the same catch-up upper
     *  bound to {@code gatherIntentionDays} that {@code gatherDecisions}/{@code gatherGratitudes}
     *  already had. */
    private IntentionFocusEntity saveFocus(LocalDate date, String text) {
        IntentionFocusEntity e = new IntentionFocusEntity();
        e.setCreatedBy(owner);
        e.setFocusDate(date);
        e.setText(text);
        IntentionFocusEntity saved = intentionFocusRepository.saveAndFlush(e);
        jdbcTemplate.update("update intention_focus set created_at = ? where id = ?",
                Timestamp.from(date.atStartOfDay(ZoneId.systemDefault()).toInstant()), saved.getId());
        return intentionFocusRepository.findById(saved.getId()).orElseThrow();
    }

    private DailyIntentionEntity saveReflection(LocalDate date, String reflection) {
        DailyIntentionEntity e = new DailyIntentionEntity();
        e.setCreatedBy(owner);
        e.setIntentionDate(date);
        e.setReflection(reflection);
        DailyIntentionEntity saved = dailyIntentionRepository.saveAndFlush(e);
        jdbcTemplate.update("update daily_intention set created_at = ? where id = ?",
                Timestamp.from(date.atStartOfDay(ZoneId.systemDefault()).toInstant()), saved.getId());
        return dailyIntentionRepository.findById(saved.getId()).orElseThrow();
    }

    /** {@code @CreationTimestamp} stamps {@code created_at} at real wall-clock "now" on insert,
     *  which is AFTER every fixed {@code day} these tests use — so {@code writtenOn} is backdated
     *  to {@code decidedOn} afterwards via a plain JDBC update (the {@code LlmLogPopulator.logAt}
     *  precedent), avoiding the self-invocation trap a {@code @Transactional} helper on this
     *  non-transactional {@link ApiIntegrationTest} would hit. */
    private DecisionEntryEntity saveDecision(LocalDate decidedOn, LocalDate reviewDue, String text) {
        DecisionEntryEntity e = new DecisionEntryEntity();
        e.setCreatedBy(owner);
        e.setDecidedOn(decidedOn);
        e.setDecisionText(text);
        e.setContextSnapshot(new DecisionContextEnvelope(null, java.time.Instant.now()));
        e.setReviewDue(reviewDue);
        DecisionEntryEntity saved = decisionEntryRepository.saveAndFlush(e);
        jdbcTemplate.update("update decision_entry set created_at = ? where id = ?",
                Timestamp.from(decidedOn.atStartOfDay(ZoneId.systemDefault()).toInstant()), saved.getId());
        return decisionEntryRepository.findById(saved.getId()).orElseThrow();
    }

    private NeedsDayEntity saveNeedsDay(LocalDate date, int energia, int hidratacio, int pihenes,
            int mozgas, int lelek, int rend, int greenCount, boolean allGreen, int streakDays) {
        NeedsDayEntity e = new NeedsDayEntity();
        e.setCreatedBy(owner);
        e.setNeedsDate(date);
        e.setEnergia(energia);
        e.setHidratacio(hidratacio);
        e.setPihenes(pihenes);
        e.setMozgas(mozgas);
        e.setLelek(lelek);
        e.setRend(rend);
        e.setGreenCount(greenCount);
        e.setAllGreen(allGreen);
        e.setStreakDays(streakDays);
        // Backdated like saveFocus/saveReflection above — gatherNeeds picked up the same
        // catch-up upper bound in the round-3 review fix (minor).
        NeedsDayEntity saved = needsDayRepository.saveAndFlush(e);
        jdbcTemplate.update("update needs_day set created_at = ? where id = ?",
                Timestamp.from(date.atStartOfDay(ZoneId.systemDefault()).toInstant()), saved.getId());
        return needsDayRepository.findById(saved.getId()).orElseThrow();
    }

    private CheckInEntity saveCheckIn(LocalDate date, String slotTime, Integer energy, Integer stress,
            Integer body, Integer mental, String note) {
        return checkInPopulator.createCheckIn(owner, date, slotTime, energy, stress, body, mental, note);
    }

    /** {@code @CreationTimestamp} stamps {@code created_at} at real wall-clock "now" on insert,
     *  which is AFTER every fixed {@code day} these tests use — so {@code createdAt} is backdated
     *  to {@code date} afterwards via a plain JDBC update (the {@code saveDecision} precedent). */
    private SleepLogEntity saveSleep(LocalDate date, Integer quality, BigDecimal durationH,
            Integer awakenings) {
        SleepLogEntity e = new SleepLogEntity();
        e.setCreatedBy(owner);
        e.setDate(date);
        e.setQuality(quality);
        e.setDurationH(durationH);
        e.setAwakenings(awakenings);
        SleepLogEntity saved = sleepLogRepository.saveAndFlush(e);
        jdbcTemplate.update("update sleep_log set created_at = ? where id = ?",
                Timestamp.from(date.atStartOfDay(ZoneId.systemDefault()).toInstant()), saved.getId());
        return sleepLogRepository.findById(saved.getId()).orElseThrow();
    }

    /** Same real-wall-clock-{@code createdAt} problem as {@link #saveSleep}; backdated identically. */
    private GratitudeEntryEntity saveGratitude(LocalDate date, String text, String lifeArea) {
        GratitudeEntryEntity e = new GratitudeEntryEntity();
        e.setCreatedBy(owner);
        e.setOccurredOn(date);
        e.setText(text);
        e.setLifeArea(lifeArea);
        GratitudeEntryEntity saved = gratitudeEntryRepository.saveAndFlush(e);
        jdbcTemplate.update("update gratitude_entry set created_at = ? where id = ?",
                Timestamp.from(date.atStartOfDay(ZoneId.systemDefault()).toInstant()), saved.getId());
        return gratitudeEntryRepository.findById(saved.getId()).orElseThrow();
    }

    /** {@code @CreationTimestamp} stamps {@code created_at} at real wall-clock "now" on insert, so
     *  it is backdated to {@code at} afterwards via a plain JDBC update — the {@code saveDecision}
     *  precedent above. */
    private void saveUserMessage(LocalDateTime at) {
        AiConversationEntity conversation = aiConversationPopulator.conversation(owner);
        AiMessageEntity message = aiMessagePopulator.message(conversation, "user", "teszt üzenet");
        jdbcTemplate.update("update ai_message set created_at = ? where id = ?",
                Timestamp.from(at.atZone(ZoneId.systemDefault()).toInstant()), message.getId());
    }

    private static LocalDate localDateOf(Instant at) {
        return at.atZone(ZoneId.systemDefault()).toLocalDate();
    }

    @Test
    void gather_fillsTrainSleepAndMesoSlices() {
        UUID owner = owner();

        MesocycleEntity meso = trainPopulator.createActiveMeso(owner);
        WorkoutSessionEntity template = trainPopulator.createTemplateDay(owner, meso.getId(), "Mell nap");
        ExerciseEntity exercise = trainPopulator.createExercise(owner, template.getId(), "Fekvenyomás", 0);
        WorkoutSessionEntity instance = trainPopulator.createWorkoutInstance(owner, template, DAY, "completed");
        trainPopulator.createLoggedSet(owner, exercise.getId(), instance.getId(), 0, "60", 8, 1);
        trainPopulator.createLoggedSet(owner, exercise.getId(), instance.getId(), 1, "60", 7, 1);

        trainPopulator.createSportSessionWithRpe(owner, DAY.minusDays(1), 8);

        RunningBlockEntity block = runningPopulator.createBlock(owner, "Sprint blokk", "active");
        runningPopulator.createRunLog(owner, block.getId(), 1, "tue-sprint", DAY.minusDays(2),
                6, 7, 90, null, 30);

        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("6.5"), 5);

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.gymDays()).anySatisfy(g -> {
            assertThat(g.date()).isEqualTo(DAY);
            assertThat(g.exercises()).singleElement().satisfies(e -> {
                assertThat(e.exerciseName()).isEqualTo("Fekvenyomás");
                assertThat(e.workingSets()).isEqualTo(2);
            });
        });
        assertThat(input.sportSessions()).singleElement().satisfies(s -> {
            assertThat(s.date()).isEqualTo(DAY.minusDays(1));
            assertThat(s.shoulderStrain()).isNull();
            assertThat(s.rpe()).isEqualByComparingTo("8");
        });
        assertThat(input.runLogs()).singleElement().satisfies(r -> {
            assertThat(r.date()).isEqualTo(DAY.minusDays(2));
            assertThat(r.rpeActual()).isEqualTo(7);
            assertThat(r.hrRecoverySec()).isEqualTo(90);
        });
        assertThat(input.sleepPoints()).singleElement().satisfies(s -> {
            assertThat(s.date()).isEqualTo(DAY);
            assertThat(s.quality()).isEqualTo(5);
        });
        assertThat(input.meso()).isNotNull();
        assertThat(input.meso().title()).isEqualTo(meso.getTitle());
        boolean expectedDeload = "Deload".equalsIgnoreCase(meso.getPhaseCurve().get(meso.getCurrentWeek() - 1));
        assertThat(input.meso().deloadWeek()).isEqualTo(expectedDeload);
        assertThat(input.trend().runsEightWeeks()).extracting(DetectorInput.RunPoint::date)
                .contains(DAY.minusDays(2));
    }

    @Test
    void gather_boundsAboveByDay_forCatchUp() {
        UUID owner = owner();

        MesocycleEntity meso = trainPopulator.createActiveMeso(owner);
        WorkoutSessionEntity template = trainPopulator.createTemplateDay(owner, meso.getId(), "Mell nap");
        trainPopulator.createExercise(owner, template.getId(), "Fekvenyomás", 0);
        trainPopulator.createWorkoutInstance(owner, template, DAY.plusDays(1), "completed");

        trainPopulator.createSportSessionWithRpe(owner, DAY.plusDays(1), 8);

        RunningBlockEntity block = runningPopulator.createBlock(owner, "Sprint blokk", "active");
        runningPopulator.createRunLog(owner, block.getId(), 1, "tue-sprint", DAY.plusDays(1),
                6, 7, 90, null, 30);

        sleepLogPopulator.createSleepLog(owner, DAY.plusDays(1), new BigDecimal("6.5"), 5);

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.gymDays()).noneMatch(g -> g.date().equals(DAY.plusDays(1)));
        assertThat(input.trend().gymEightWeeks()).noneMatch(g -> g.date().equals(DAY.plusDays(1)));
        assertThat(input.sportSessions()).noneMatch(s -> s.date().equals(DAY.plusDays(1)));
        assertThat(input.runLogs()).noneMatch(r -> r.date().equals(DAY.plusDays(1)));
        assertThat(input.trend().runsEightWeeks()).noneMatch(r -> r.date().equals(DAY.plusDays(1)));
        assertThat(input.sleepPoints()).noneMatch(s -> s.date().equals(DAY.plusDays(1)));
    }

    @Test
    void gather_nullMeso_whenNoActive() {
        UUID owner = databasePopulator.populateUser("character-signal-reads-second@test.local");

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.meso()).isNull();
        assertThat(input.gymDays()).isEmpty();
        assertThat(input.sportSessions()).isEmpty();
        assertThat(input.runLogs()).isEmpty();
        assertThat(input.sleepPoints()).isEmpty();
        assertThat(input.trend().runsEightWeeks()).isEmpty();
        assertThat(input.trend().gymEightWeeks()).isEmpty();
    }

    @Test
    void gather_fillsMealAndWaterSeries_withRealTargetsAndNovaShare() {
        UUID owner = owner();

        mealPopulator.createMealWithItems(owner, DAY, "dinner",
                List.of(new MealPopulator.Line("Csirke", "600", "50", "10", "20", (short) 1),
                        new MealPopulator.Line("Chips", "400", "5", "40", "25", (short) 4)));
        waterLogPopulator.createWaterLog(owner, DAY, 2500);

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().mealDays()).singleElement().satisfies(m -> {
            assertThat(m.date()).isEqualTo(DAY);
            assertThat(m.kcal()).isEqualByComparingTo("1000");
            assertThat(m.proteinG()).isEqualByComparingTo("55");
            // both lines carry a NOVA class -> full coverage; 400 of 1000 kcal are NOVA-4
            assertThat(m.novaCoveragePct()).isEqualByComparingTo("1.0000");
            assertThat(m.nova4KcalShare()).isEqualByComparingTo("0.4000");
            // no active goal -> config fallback (mezo.nutrition.kcal / .p)
            assertThat(m.kcalTarget()).isEqualByComparingTo("3100");
            assertThat(m.proteinTarget()).isEqualByComparingTo("220");
            assertThat(m.meals()).singleElement().satisfies(p ->
                    assertThat(p.slot()).isEqualTo("dinner"));
        });
        assertThat(input.trend().waterDays()).singleElement().satisfies(w -> {
            assertThat(w.date()).isEqualTo(DAY);
            assertThat(w.amountMl()).isEqualTo(2500);
            assertThat(w.targetMl()).isEqualTo(4000);
        });
        // the 14-day mealDates presence set is still derived correctly from the same read
        assertThat(input.mealDates()).contains(DAY);
    }

    /** mezo-r36n9.585: 150 g of a food whose label speaks of 100 g is one and a half times the label. */
    @Test
    void gather_countsWhatWasEaten_notTheLabelPortion() {
        UUID owner = owner();
        mealPopulator.createPantryMeal(owner, pantryPopulator.createFood(owner, "Csirkemell", null), DAY);

        assertThat(signalReads.gather(owner, DAY).trend().mealDays()).singleElement().satisfies(m -> {
            assertThat(m.kcal()).isEqualByComparingTo("165");
            assertThat(m.proteinG()).as("whole grams, as the meal page shows it").isEqualByComparingTo("35");
            assertThat(m.meals()).singleElement()
                    .satisfies(p -> assertThat(p.kcal()).isEqualByComparingTo("165"));
        });
    }

    /**
     * mezo-32m82: the meal-day kcal target is the SERVED target — an unplanned logged session on the
     * meal day (no sport slot that weekday) raises it by its persisted net kcal, exactly as the
     * Fuel day does.
     */
    @Test
    void gather_mealDayKcalTargetCreditsUnplannedMovement_likeTheFuelDay() {
        UUID owner = owner();
        int segKcal = 2600;
        int sessionKcal = 450;
        goalPopulator.createGoalFull(owner, DAY.minusDays(2), DAY.plusWeeks(8),
                new GoalPrescriptionJson(null, "formula",
                        List.of(new GoalPrescriptionJson.Segment(1, 12, "vágás", segKcal, 180, 250, 80,
                                null, null, null, null, null, null, null)),
                        null, null),
                4, "06:30", "22:30");
        trainPopulator.withKcal(trainPopulator.createSportSession(owner, DAY), sessionKcal);
        mealPopulator.createMealWithItems(owner, DAY, "dinner",
                List.of(new MealPopulator.Line("Csirke", "600", "50", "10", "20", (short) 1)));

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().mealDays()).singleElement().satisfies(m ->
                assertThat(m.kcalTarget()).isEqualByComparingTo(BigDecimal.valueOf(segKcal + sessionKcal)));
    }

    @Test
    void gather_boundsMealAndWaterAboveByDay_forCatchUp() {
        UUID owner = owner();

        mealPopulator.createMealWithItems(owner, DAY.plusDays(1), "lunch",
                List.of(new MealPopulator.Line("Későbbi", "500", "30", "40", "15", (short) 2)));
        waterLogPopulator.createWaterLog(owner, DAY.plusDays(1), 3000);

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().mealDays()).isEmpty();
        assertThat(input.trend().waterDays()).isEmpty();
        assertThat(input.mealDates()).isEmpty();
    }

    @Test
    void gather_fillsCheckinScales_andKeepsCheckinCountSemantics() {
        UUID owner = owner();
        checkInPopulator.createCheckIn(owner, DAY, "06:30", 8, 3, 7, 8, null);
        checkInPopulator.createCheckIn(owner, DAY, "18:00", 6, 5, 7, 6, null);

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().checkinDays()).singleElement().satisfies(c -> {
            assertThat(c.date()).isEqualTo(DAY);
            assertThat(c.count()).isEqualTo(2);
            assertThat(c.energy()).isEqualByComparingTo("7.00");
            assertThat(c.stress()).isEqualByComparingTo("4.00");
        });
        // unchanged legacy semantics: an entry for every day of the 14-day window, zeros included
        assertThat(input.checkinCounts()).hasSize(14);
        assertThat(input.checkinCounts().get(DAY)).isEqualTo(2);
        assertThat(input.checkinCounts().get(DAY.minusDays(1))).isZero();
    }

    @Test
    void gather_medCycle_marksStaleDays_andBoundsAboveByDay() {
        UUID owner = owner();
        var med = medicationPopulator.createMedication(owner);
        medicationDosePopulator.createDose(owner, med.getId(), DAY.minusDays(2), new BigDecimal("6"));
        medicationDosePopulator.createDose(owner, med.getId(), DAY.plusDays(1), new BigDecimal("6")); // must not leak

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().med()).isNotNull();
        assertThat(input.trend().med().days()).anySatisfy(d -> {
            assertThat(d.date()).isEqualTo(DAY);
            assertThat(d.cycleDay()).isEqualTo(3);      // dose 2 days ago -> day 3, 1-based
            assertThat(d.daysSinceDose()).isEqualTo(2);
            assertThat(d.stale()).isFalse();
        });
        assertThat(input.trend().med().days()).noneMatch(d -> d.date().isAfter(DAY));
        // days more than one cycle after the last dose are marked stale, not silently clamped
        DetectorInput later = signalReads.gather(owner, DAY.plusDays(20));
        assertThat(later.trend().med().days()).anySatisfy(d -> {
            assertThat(d.date()).isEqualTo(DAY.plusDays(20));
            assertThat(d.stale()).isTrue();
        });
    }

    @Test
    void gather_absentStackAndMedication_readAsNull_notZero() {
        UUID owner = owner();

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().stack()).isNull();
        assertThat(input.trend().med()).isNull();
        assertThat(input.trend().mealDays()).isEmpty();
        assertThat(input.trend().waterDays()).isEmpty();
    }

    @Test
    void gather_stack_readsProtocolItemsAndIntakes_boundedAboveByDay() {
        UUID owner = owner();
        var creatine = pantryPopulator.createSupplement(owner, "Kreatin");
        var protocol = fuelPopulator.createActiveProtocol(owner);
        fuelPopulator.createProtocolItem(owner, protocol.getId(), creatine.getId(), "wake", null);
        supplementIntakePopulator.createIntake(owner, creatine.getId(), DAY, "wake");
        supplementIntakePopulator.createIntake(owner, creatine.getId(), DAY.plusDays(1), "wake");

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().stack()).isNotNull();
        assertThat(input.trend().stack().items()).singleElement().satisfies(i -> {
            assertThat(i.name()).isEqualTo("Kreatin");
            assertThat(i.slotKey()).isEqualTo("wake");
            // startedOn is carried so the detector can refuse to score days that PREDATE the item
            assertThat(i.startedOn()).isEqualTo(java.time.LocalDate.now());
        });
        assertThat(input.trend().stack().days()).singleElement().satisfies(d -> {
            assertThat(d.date()).isEqualTo(DAY);
            assertThat(d.takenPantryItemIds()).containsExactly(creatine.getId());
        });
    }

    @Test
    void gather_shouldPairFocusCountWithReflection_andKeepUnclosedDaysWithNullReflection() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        saveFocus(day.minusDays(1), "reggeli fókusz");
        saveFocus(day.minusDays(1), "második fókusz");
        saveReflection(day.minusDays(1), DailyIntentionEntity.REFLECTION_PARTIAL);
        saveFocus(day, "csak fókusz, lezárás nélkül");

        List<DetectorInput.IntentionDayPoint> days = signalReads.gather(owner, day).trend().intentionDays();

        assertThat(days).hasSize(2);
        assertThat(days.get(0).focusCount()).isEqualTo(2);
        assertThat(days.get(0).reflection()).isEqualTo(DailyIntentionEntity.REFLECTION_PARTIAL);
        assertThat(days.get(1).focusCount()).isEqualTo(1);
        assertThat(days.get(1).reflection()).isNull();
    }

    @Test
    void gather_shouldDropAFocusDayWrittenAfterTheObservedDay() {
        // Minor round-3 review fix: gatherIntentionDays didn't apply the same catch-up upper
        // bound gatherDecisions/gatherGratitudes already do.
        LocalDate day = LocalDate.of(2026, 5, 20);
        IntentionFocusEntity late = saveFocus(day.minusDays(1), "később írt fókusz");
        jdbcTemplate.update("update intention_focus set created_at = ? where id = ?",
                Timestamp.from(day.plusDays(3).atStartOfDay(ZoneId.systemDefault()).toInstant()),
                late.getId());

        List<DetectorInput.IntentionDayPoint> days = signalReads.gather(owner, day).trend().intentionDays();

        assertThat(days).isEmpty();
    }

    @Test
    void gather_shouldDropANeedsDayWrittenAfterTheObservedDay() {
        // Minor round-3 review fix: gatherNeeds didn't apply the same catch-up upper bound.
        LocalDate day = LocalDate.of(2026, 5, 20);
        NeedsDayEntity late = saveNeedsDay(day.minusDays(1), 80, 80, 80, 80, 80, 80, 6, true, 3);
        jdbcTemplate.update("update needs_day set created_at = ? where id = ?",
                Timestamp.from(day.plusDays(3).atStartOfDay(ZoneId.systemDefault()).toInstant()),
                late.getId());

        assertThat(signalReads.gather(owner, day).trend().needs()).isNull();
    }

    @Test
    void gather_shouldTreatAReviewAfterTheObservedDay_asStillUnreviewed() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        DecisionEntryEntity e = saveDecision(day.minusDays(10), day.minusDays(3), "döntés szövege");
        e.setReviewedAt(day.plusDays(2).atStartOfDay(ZoneId.systemDefault()).toInstant());
        e.setOutcomeRating((short) 5);
        decisionEntryRepository.save(e);

        DetectorInput.DecisionPoint p = signalReads.gather(owner, day).trend().decisions().getFirst();

        assertThat(p.reviewedOn()).isNull();
        assertThat(p.outcomeRating()).isNull();
    }

    @Test
    void gather_shouldReturnNullNeedsContext_whenNoDayWasEverClosed() {
        assertThat(signalReads.gather(owner, LocalDate.of(2026, 5, 20)).trend().needs()).isNull();
    }

    @Test
    void gather_shouldCarryTheConfiguredGreenThreshold_andThePerDayStreakSnapshot() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        saveNeedsDay(day.minusDays(1), 80, 80, 80, 80, 80, 80, 6, true, 4);
        saveNeedsDay(day, 80, 30, 80, 80, 80, 80, 5, false, 0);

        DetectorInput.NeedsContext ctx = signalReads.gather(owner, day).trend().needs();

        assertThat(ctx.greenThreshold()).isEqualTo(60);
        assertThat(ctx.days()).extracting(DetectorInput.NeedsDayPoint::streakDays)
                .containsExactly(4, 0);
    }

    @Test
    void gather_shouldTruncateDecisionEvidence_andNeverExceedTheEvidenceBudget() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        saveDecision(day.minusDays(2), day.plusDays(5), "x".repeat(400));

        String preview = signalReads.gather(owner, day).trend().decisions().getFirst().textPreview();

        assertThat(preview).hasSizeLessThanOrEqualTo(121).endsWith("…");
    }

    @Test
    void gather_shouldUseCreatedAtNotSavedAt_forTheCheckinWriteTime() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        CheckInEntity c = saveCheckIn(day, "07:00", 6, 4, 6, 6, null);
        c.setSavedAt(day.plusDays(3).atTime(18, 0).atZone(ZoneId.systemDefault()).toInstant());
        checkInRepository.save(c);

        DetectorInput.CheckinSlotPoint p = signalReads.gather(owner, day).trend().checkinSlots().getFirst();

        assertThat(p.writtenAt().toLocalDate()).isEqualTo(localDateOf(c.getCreatedAt()));
        assertThat(p.slotTime()).isEqualTo("07:00");
    }

    @Test
    void gather_shouldTagLatenciesByGenre_andDropRecordsWrittenAfterTheObservedDay() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        saveSleep(day.minusDays(1), 7, new BigDecimal("7.5"), 1);
        saveGratitude(day.minusDays(1), "hála", "connection");
        // written genuinely AFTER `day` — must be dropped, unlike the two same-day rows above.
        GratitudeEntryEntity late = saveGratitude(day.minusDays(2), "később írt hála", "connection");
        jdbcTemplate.update("update gratitude_entry set created_at = ? where id = ?",
                Timestamp.from(day.plusDays(3).atStartOfDay(ZoneId.systemDefault()).toInstant()),
                late.getId());

        List<DetectorInput.LogLatencyPoint> pts = signalReads.gather(owner, day).trend().logLatencies();

        assertThat(pts).extracting(DetectorInput.LogLatencyPoint::genre)
                .containsOnly("esemeny", "reflexio");
        assertThat(pts).allSatisfy(p -> assertThat(p.writtenDate()).isBeforeOrEqualTo(day));
        // the late-written row's about-date must NOT surface — proves the writtenOn > day guard bites
        assertThat(pts).noneMatch(p -> p.aboutDate().equals(day.minusDays(2)));
    }

    @Test
    void gather_shouldBoundChatTimesAboveByTheObservedDay() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        saveUserMessage(day.atTime(23, 30));
        saveUserMessage(day.plusDays(1).atTime(1, 0));

        assertThat(signalReads.gather(owner, day).trend().userChatTimes())
                .allSatisfy(t -> assertThat(t.toLocalDate()).isBeforeOrEqualTo(day));
    }

    @Test
    void gather_shouldReadLogLatenciesAndChatTimesOverTheFullEightWeekTrendWindow() {
        // I4 (round-3 review fix): both reads used to be bounded below at day-13 (the 14-day
        // detector window), one day too short for detectors that evaluate that window BOTH as of
        // `day` and as of `day-1` (TrailingWindow's own javadoc). 20 days ago is well outside a
        // 14-day window but well inside the 8-week (56-day) trend window every sibling read uses.
        LocalDate day = LocalDate.of(2026, 5, 20);
        saveSleep(day.minusDays(20), 7, new BigDecimal("7.5"), 1);
        saveUserMessage(day.minusDays(20).atTime(23, 30));

        DetectorInput input = signalReads.gather(owner, day);

        assertThat(input.trend().logLatencies())
                .anyMatch(p -> p.aboutDate().equals(day.minusDays(20)));
        assertThat(input.trend().userChatTimes())
                .anyMatch(t -> t.toLocalDate().equals(day.minusDays(20)));
    }

    private MentionEntity saveMention(UUID personId, LocalDateTime at, String contextLabel) {
        MentionEntity m = mentionPopulator.createMention(owner, personId,
                at.atZone(ZoneId.systemDefault()).toInstant(), null);
        m.setContextLabel(contextLabel);
        return mentionRepository.saveAndFlush(m);
    }

    /** An assistant row carrying one executed tool call, created_at backdated (the saveFocus idiom). */
    private AiMessageEntity saveToolCallRow(AiConversationEntity conversation, LocalDateTime at, String toolName) {
        AiMessageEntity m = aiMessagePopulator.message(conversation, "assistant", "…");
        m.setToolCalls(new ToolCallsEnvelope(List.of(new ToolCallsEnvelope.ToolCall("tool", toolName, "days=7"))));
        AiMessageEntity saved = aiMessageRepository.saveAndFlush(m);
        jdbcTemplate.update("update ai_message set created_at = ? where id = ?",
                Timestamp.from(at.atZone(ZoneId.systemDefault()).toInstant()), saved.getId());
        return saved;
    }

    @Test
    void gather_readsMentionsWithContextLabel_boundedAboveByDay() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        UUID person = personPopulator.createPerson(owner, "Petra").getId();
        saveMention(person, day.atTime(18, 0), "munka");
        saveMention(person, day.minusDays(30).atTime(9, 0), null);
        saveMention(person, day.plusDays(1).atTime(8, 0), "csalad");

        List<DetectorInput.MentionPoint> mentions = signalReads.gather(owner, day).trend().mentions();

        assertThat(mentions).extracting(DetectorInput.MentionPoint::date)
                .containsExactly(day.minusDays(30), day);
        assertThat(mentions).extracting(DetectorInput.MentionPoint::contextLabel).containsExactly(null, "munka");
        assertThat(mentions).allSatisfy(m -> assertThat(m.personId()).isEqualTo(person));
    }

    @Test
    void gather_readsAssistantToolCallsWithConversationTitle_boundedAboveByDay() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        AiConversationEntity conv = aiConversationPopulator.conversation(owner,
                "Mennyit aludtam a héten, és mit mond a súlytrend?", day.atStartOfDay(ZoneId.systemDefault()).toInstant());
        saveToolCallRow(conv, day.atTime(21, 0), "get_recovery");
        saveToolCallRow(conv, day.plusDays(1).atTime(1, 0), "get_weight_trend");
        saveUserMessage(day.atTime(20, 59)); // a user row: never a tool-call point

        List<DetectorInput.ChatToolCallPoint> calls = signalReads.gather(owner, day).trend().chatToolCalls();

        assertThat(calls).singleElement().satisfies(c -> {
            assertThat(c.date()).isEqualTo(day);
            assertThat(c.conversationId()).isEqualTo(conv.getId());
            assertThat(c.toolName()).isEqualTo("get_recovery");
            assertThat(c.titlePreview()).isEqualTo("Mennyit aludtam a héten, és mit mond a súlytrend?");
        });
    }

    /** mezo-o8tcu: a soft-deleted conversation whose messages stayed live killed the nightly pass
     *  for 49 nights (EntityNotFoundException on the title proxy → rollback-only → FAILED). Its
     *  tool calls are simply not evidence any more; the live conversation's still are. */
    @Test
    void gather_skipsToolCallsOfASoftDeletedConversation_neverThrows() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        AiConversationEntity gone = aiConversationPopulator.conversation(owner,
                "Törölt beszélgetés", day.atStartOfDay(ZoneId.systemDefault()).toInstant());
        AiConversationEntity live = aiConversationPopulator.conversation(owner,
                "Élő beszélgetés", day.atStartOfDay(ZoneId.systemDefault()).toInstant());
        saveToolCallRow(gone, day.atTime(10, 0), "get_recovery");
        saveToolCallRow(live, day.atTime(11, 0), "get_weight_trend");
        jdbcTemplate.update("update ai_conversation set is_deleted = true where id = ?", gone.getId());

        List<DetectorInput.ChatToolCallPoint> calls = signalReads.gather(owner, day).trend().chatToolCalls();

        assertThat(calls).singleElement().satisfies(c -> {
            assertThat(c.conversationId()).isEqualTo(live.getId());
            assertThat(c.toolName()).isEqualTo("get_weight_trend");
        });
    }

    // ── Check-in 2.0 (mezo-ck2, plan Task 6) ────────────────────────────────────

    @Test
    void gather_checkin2_dayMeansAndPainRegions_nullWhenNobodyAnswered() {
        checkInPopulator.createCheckIn(owner, DAY, "06:30", e -> {
            e.setMood(8);
            e.setRested(6);
            e.setSoreness(4);
            e.setPain(true);
            e.setPainRegions(List.of(PainRegion.TERD, PainRegion.DEREK));
            e.setPainIntensity(5);
            e.setMotivation(7);
        });
        checkInPopulator.createCheckIn(owner, DAY, "20:00", e -> {
            e.setMood(6);
            e.setSoreness(2);
            e.setPain(true);
            e.setPainRegions(List.of(PainRegion.DEREK));
            e.setPainIntensity(3);
            e.setCraving(9);
            e.setDigestion(4);
            e.setConnection(8);
            e.setDayRating(7);
        });

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().checkinDays()).singleElement().satisfies(c -> {
            assertThat(c.count()).isEqualTo(2);
            assertThat(c.energy()).isNull();
            assertThat(c.mood()).isEqualByComparingTo("7.00");
            assertThat(c.rested()).isEqualByComparingTo("6.00");
            assertThat(c.soreness()).isEqualByComparingTo("3.00");
            assertThat(c.painIntensity()).isEqualByComparingTo("4.00");
            assertThat(c.motivation()).isEqualByComparingTo("7.00");
            assertThat(c.hunger()).isNull();
            assertThat(c.craving()).isEqualByComparingTo("9.00");
            assertThat(c.digestion()).isEqualByComparingTo("4.00");
            assertThat(c.connection()).isEqualByComparingTo("8.00");
            assertThat(c.dayRating()).isEqualByComparingTo("7.00");
            assertThat(c.painRegions()).containsExactly(PainRegion.DEREK, PainRegion.TERD);
        });
        assertThat(input.trend().checkinSlots()).extracting(DetectorInput.CheckinSlotPoint::slotTime,
                        DetectorInput.CheckinSlotPoint::motivation, DetectorInput.CheckinSlotPoint::digestion)
                .containsExactly(org.assertj.core.groups.Tuple.tuple("06:30", 7, null),
                        org.assertj.core.groups.Tuple.tuple("20:00", null, 4));
    }

    @Test
    void gather_checkin2_textMoodsHabitsSleepGoalSessionTypeAndMealItems() {
        // text moods: newest version per source wins, unsure rows carry no number, and a signal
        // extracted AFTER the observed day is dropped (catch-up honesty)
        UUID journal = UUID.randomUUID();
        TextSignalEntity v1 = textSignalPopulator.signal(owner, TextSignalEntity.SOURCE_JOURNAL, journal,
                DAY.minusDays(1), 2, null, null, List.of(), List.of(), 1);
        TextSignalEntity v2 = textSignalPopulator.signal(owner, TextSignalEntity.SOURCE_JOURNAL, journal,
                DAY.minusDays(1), 4, null, null, List.of(), List.of(), 2);
        TextSignalEntity chat = textSignalPopulator.signal(owner, TextSignalEntity.SOURCE_CHAT_DAY, UUID.randomUUID(),
                DAY.minusDays(1), 5, null, null, List.of(), List.of());
        TextSignalEntity unsure = textSignalPopulator.signal(owner, TextSignalEntity.SOURCE_CHAT_DAY, UUID.randomUUID(),
                DAY.minusDays(2), 1, null, null, List.of(), List.of());
        unsure.setConfidence(TextSignalEntity.CONFIDENCE_UNSURE);
        textSignalPopulator.save(unsure);
        for (TextSignalEntity s : List.of(v1, v2, chat, unsure)) {
            jdbcTemplate.update("update text_signal set created_at = ? where id = ?",
                    Timestamp.from(DAY.atStartOfDay(ZoneId.systemDefault()).toInstant()), s.getId());
        }
        textSignalPopulator.signal(owner, TextSignalEntity.SOURCE_CHAT_DAY, UUID.randomUUID(),
                DAY, 1, null, null, List.of(), List.of()); // created "now" — after DAY

        habitPopulator.row(owner, DAY, "morning_sunlight", "done");
        habitPopulator.row(owner, DAY, "caffeine_cutoff", "missed");
        sleepGoalPopulator.goal(owner, 450, "WAKE", "06:45", 15);

        MesocycleEntity meso = trainPopulator.createActiveMeso(owner);
        WorkoutSessionEntity template = trainPopulator.createWorkoutSession(owner, meso.getId(), "Hétfő", "Láb",
                0, "active");
        trainPopulator.createWorkoutInstance(owner, template, DAY, "completed");

        mealPopulator.createMealWithItems(owner, DAY, "lunch", List.of(
                new MealPopulator.Line("Vörösbab", "300", "20", "40", "2", (short) 1),
                new MealPopulator.Line("Rizs", "350", "7", "75", "1", (short) 1)));

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().textMoods()).singleElement().satisfies(t -> {
            assertThat(t.date()).isEqualTo(DAY.minusDays(1));
            assertThat(t.mood()).isEqualByComparingTo("4.50"); // mean of journal v2 (4) + chat (5)
        });
        assertThat(input.trend().habitDays()).singleElement().satisfies(h -> {
            assertThat(h.date()).isEqualTo(DAY);
            assertThat(h.planned()).isEqualTo(2);
            assertThat(h.done()).isEqualTo(1);
        });
        assertThat(input.trend().sleepGoalMinutes()).isEqualTo(450);
        assertThat(input.trend().gymEightWeeks()).singleElement()
                .satisfies(g -> assertThat(g.sessionType()).isEqualTo("Láb"));
        assertThat(input.trend().mealDays()).singleElement().satisfies(m ->
                assertThat(m.meals()).singleElement().satisfies(p ->
                        assertThat(p.itemNames()).containsExactly("vörösbab", "rizs")));
    }

    @Test
    void gather_checkin2_absentSleepGoalReadsNull() {
        assertThat(signalReads.gather(owner, DAY).trend().sleepGoalMinutes()).isNull();
    }

    @Test
    void gather_sleepPointCarriesParsedClocks_nullWhenAbsentOrMalformed() {
        LocalDate day = LocalDate.of(2026, 5, 20);
        sleepLogPopulator.createSleepLog(owner, day, "23:30", "07:15", new BigDecimal("7.5"));
        sleepLogPopulator.createSleepLog(owner, day.minusDays(1), new BigDecimal("7.0"), 7);
        SleepLogEntity bad = sleepLogPopulator.createSleepLog(owner, day.minusDays(2), "late", "07:00", new BigDecimal("7.0"));

        List<DetectorInput.SleepPoint> sleep = signalReads.gather(owner, day).trend().sleepEightWeeks();

        DetectorInput.SleepPoint parsed = sleep.stream().filter(s -> s.date().equals(day)).findFirst().orElseThrow();
        assertThat(parsed.bedtime()).isEqualTo(java.time.LocalTime.of(23, 30));
        assertThat(parsed.wakeup()).isEqualTo(java.time.LocalTime.of(7, 15));
        assertThat(sleep.stream().filter(s -> s.date().equals(day.minusDays(1))).findFirst().orElseThrow().bedtime()).isNull();
        DetectorInput.SleepPoint malformed = sleep.stream().filter(s -> s.date().equals(bad.getDate())).findFirst().orElseThrow();
        assertThat(malformed.bedtime()).isNull();
        assertThat(malformed.wakeup()).isEqualTo(java.time.LocalTime.of(7, 0));
    }

    /** Kihagyás S3 (mezo-q4xt2.3): a GUIDANCE (illness) or ESTIMATE (travel) day never reaches the adherence detectors. */
    @Test
    void gather_omitsUnjudgedFuelDays_fromTheMealRows() {
        UUID owner = owner();
        mealPopulator.createMealWithItems(owner, DAY, "dinner",
                List.of(new MealPopulator.Line("Csirke", "600", "50", "10", "20", (short) 1)));
        mealPopulator.createMealWithItems(owner, DAY.minusDays(1), "dinner",
                List.of(new MealPopulator.Line("Csirke", "600", "50", "10", "20", (short) 1)));
        mealPopulator.createMealWithItems(owner, DAY.minusDays(2), "dinner",
                List.of(new MealPopulator.Line("Csirke", "600", "50", "10", "20", (short) 1)));
        recoveryPeriodPopulator.ended(owner, Reason.ILLNESS, DAY, DAY.plusDays(1));
        recoveryPeriodPopulator.ended(owner, Reason.TRAVEL, DAY.minusDays(1), DAY);

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().mealDays()).extracting(DetectorInput.MealDayPoint::date)
                .containsExactly(DAY.minusDays(2));
        // unjudged is not unlogged: the gap detectors still see the meals
        assertThat(input.mealDates()).containsExactlyInAnyOrder(DAY, DAY.minusDays(1), DAY.minusDays(2));
    }

    /** A protocol item eaten as part of a meal (a coffee logged under Ital) counts on a ticked day. */
    @Test
    void gather_stack_countsAMealLoggedItemAsTaken_onlyOnDaysWithATick() {
        UUID owner = owner();
        var creatine = pantryPopulator.createSupplement(owner, "Kreatin");
        var coffee = pantryPopulator.createSupplement(owner, "Gombakávé");
        var protocol = fuelPopulator.createActiveProtocol(owner);
        fuelPopulator.createProtocolItem(owner, protocol.getId(), creatine.getId(), "wake", null);
        fuelPopulator.createProtocolItem(owner, protocol.getId(), coffee.getId(), "wake", null);
        supplementIntakePopulator.createIntake(owner, creatine.getId(), DAY, "wake");
        mealPopulator.createPantryMeal(owner, coffee, DAY);
        mealPopulator.createPantryMeal(owner, coffee, DAY.minusDays(1));

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().stack().days()).singleElement().satisfies(d -> {
            assertThat(d.date()).isEqualTo(DAY);
            assertThat(d.takenPantryItemIds()).containsExactlyInAnyOrder(creatine.getId(), coffee.getId());
        });
    }

    /** An injury day (MAINTENANCE) stays in, judged against a target without the goal deficit. */
    @Test
    void gather_dropsTheDeficitFromTheTarget_onAMaintenanceDay() {
        UUID owner = owner();
        BigDecimal bmr = new BigDecimal("1963");
        BigDecimal neatBaseline = new BigDecimal("2356");
        int balance = -327;
        GoalEntity goal = goalPopulator.createGoalFull(owner, DAY.minusDays(2), DAY.plusWeeks(8),
                new GoalPrescriptionJson(null, "formula",
                        List.of(new GoalPrescriptionJson.Segment(1, 12, "vágás", 2600, 180, 250, 80,
                                null, null, null, balance, null, null, null)),
                        null, null),
                4, "06:30", "22:30");
        goal.setTdeeBootstrap(new TdeeBootstrapJson(bmr, new BigDecimal("1.2"), neatBaseline,
                new BigDecimal("570"), neatBaseline.add(new BigDecimal("570")), "MSJ",
                OffsetDateTime.of(2026, 6, 8, 8, 0, 0, 0, ZoneOffset.UTC), 2));
        goalRepository.saveAndFlush(goal);
        mealPopulator.createMealWithItems(owner, DAY, "dinner",
                List.of(new MealPopulator.Line("Csirke", "600", "50", "10", "20", (short) 1)));
        mealPopulator.createMealWithItems(owner, DAY.minusDays(1), "dinner",
                List.of(new MealPopulator.Line("Csirke", "600", "50", "10", "20", (short) 1)));
        recoveryPeriodPopulator.ended(owner, Reason.INJURY, DAY, DAY.plusDays(1));

        DetectorInput input = signalReads.gather(owner, DAY);

        assertThat(input.trend().mealDays()).hasSize(2);
        assertThat(input.trend().mealDays()).filteredOn(m -> m.date().equals(DAY)).singleElement()
                .satisfies(m -> assertThat(m.kcalTarget()).isEqualByComparingTo("2356"));
        assertThat(input.trend().mealDays()).filteredOn(m -> m.date().equals(DAY.minusDays(1))).singleElement()
                .satisfies(m -> assertThat(m.kcalTarget()).isEqualByComparingTo("2029"));
    }
}
