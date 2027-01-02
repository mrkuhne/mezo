package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.capacity.service.CapacityDayService;
import io.mrkuhne.mezo.feature.fuel.entity.ProtocolItemEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.nutrition.service.DailyTargets;
import io.mrkuhne.mezo.feature.nutrition.service.NovaRule;
import io.mrkuhne.mezo.feature.nutrition.service.Sensitivity;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityLevel;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityProfile;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityService;
import io.mrkuhne.mezo.feature.season.SeasonFixture;
import io.mrkuhne.mezo.feature.season.service.SeasonService;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.BiometricProfilePopulator;
import io.mrkuhne.mezo.support.populator.CalendarEventPopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.LifeGoalPopulator;
import io.mrkuhne.mezo.support.populator.MedicationDosePopulator;
import io.mrkuhne.mezo.support.populator.MedicationPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.ProtocolPopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.Arrays;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** What holds for longer than a day, one reader per {@link StandingType} (mezo-r36n9.585, spec §5.1). */
@Transactional
@Import(SeasonFixture.class)
class StandingReadersIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 10);

    @Autowired private List<StandingReader> readers;
    @Autowired private EntityManager em;
    @Autowired private UserPopulator users;
    @Autowired private BiometricProfilePopulator profiles;
    @Autowired private SensitivityService sensitivities;
    @Autowired private GoalPopulator goals;
    @Autowired private TrainPopulator train;
    @Autowired private RunningPopulator running;
    @Autowired private PantryItemPopulator pantry;
    @Autowired private ProtocolPopulator protocols;
    @Autowired private MedicationPopulator medications;
    @Autowired private MedicationDosePopulator doses;
    @Autowired private SleepGoalPopulator sleepGoals;
    @Autowired private LifeGoalPopulator lifeGoals;
    @Autowired private IntentionPopulator intentions;
    @Autowired private WeightLogPopulator weights;
    @Autowired private RecoveryPeriodPopulator recoveries;
    @Autowired private SeasonFixture seasons;
    @Autowired private SeasonService seasonService;
    @Autowired private FuelDayService fuelDays;
    @Autowired private CapacityDayService capacityDays;
    @Autowired private CalendarEventPopulator calendar;

    private UUID user;

    @BeforeEach
    void setUp() {
        user = users.createUser().getId();
    }

    @Test
    void everyTypeHasExactlyOneReader() {
        assertThat(readers).extracting(StandingReader::type)
            .containsExactlyInAnyOrderElementsOf(Arrays.asList(StandingType.values()));
    }

    @Test
    void ownerWithNothingSetHasNoInventedState() {
        assertThat(Arrays.stream(StandingType.values())
            // the fallback day target and the worked-out capacity exist for everybody
            .filter(t -> t != StandingType.TARGETS && t != StandingType.CAPACITY)
            .flatMap(t -> read(t, DAY).stream())).isEmpty();
    }

    @Test
    void profileSaysTheBodyAndTheForbiddenFoods() {
        profiles.create(user);
        sensitivities.save(user, new SensitivityProfile(List.of(
            new Sensitivity("laktóz", SensitivityLevel.INTOLERANCE, "kis adag mehet"),
            new Sensitivity("mogyoró", SensitivityLevel.ALLERGY, null)), NovaRule.defaults()));

        List<StandingFact> facts = read(StandingType.PROFILE, DAY);

        assertThat(facts).extracting(StandingFact::headline)
            .containsExactly("180 cm, 35 év, férfi", "ételérzékenység: laktóz (intolerancia)",
                "ételérzékenység: mogyoró (allergia)");
        assertThat(facts.get(1).detail()).isEqualTo("kis adag mehet");
    }

    @Test
    void weightTrendIsTheOneOfTheDayAsked() {
        weights.createWeightLog(user, DAY.minusDays(21), new BigDecimal("84.0"));
        weights.createWeightLog(user, DAY.minusDays(14), new BigDecimal("83.0"));
        weights.createWeightLog(user, DAY.minusDays(9), new BigDecimal("82.4"));
        weights.createWeightLog(user, DAY.plusDays(3), new BigDecimal("60.0")); // the day asked knows nothing of it

        StandingFact fact = only(StandingType.WEIGHT_TREND);

        assertThat(fact.headline()).matches("8[23],\\d kg, heti -0,\\d+ kg "
            + "\\(az összes eddigi mérésből számolt átlagos ütem, -0,\\d+%/hét\\)");
        assertThat(fact.detail()).contains("az utolsó 4 hétben heti -0,", "utolsó mérés 2026-06-01: 82,4 kg");
    }

    @Test
    void oneWeighInHasNoPaceYet() {
        weights.createWeightLog(user, DAY.minusDays(2), new BigDecimal("81.5"));

        StandingFact fact = only(StandingType.WEIGHT_TREND);

        assertThat(fact.headline()).isEqualTo("81,5 kg, ütem még nincs");
        assertThat(fact.detail()).isEqualTo("utolsó mérés 2026-06-08: 81,5 kg");
    }

    @Test
    void runningRecoverySaysTheDayAndAsksForPatience() {
        recoveries.open(user, PlannedSkipEntity.Reason.ILLNESS, DAY.minusDays(2),
            RecoveryPeriodEntity.Estimate.FEW_DAYS);

        StandingFact fact = only(StandingType.RECOVERY);

        assertThat(fact.headline()).startsWith("most is tart: beteg, 3. nap");
        assertThat(fact.detail()).contains("ne sürgesd az edzést", "elmaradást ne említs");
    }

    @Test
    void releasedDayOfARecoveryMayHaveTraining() {
        recoveries.release(recoveries.open(user, PlannedSkipEntity.Reason.INJURY, DAY.minusDays(1),
            RecoveryPeriodEntity.Estimate.FEW_DAYS), DAY, true);

        assertThat(only(StandingType.RECOVERY).detail()).contains("erre a napra feloldotta")
            .doesNotContain("ne sürgesd");
    }

    @Test
    void endedRecoveryCountsTheLighterWorkoutsBack() {
        recoveries.ended(user, PlannedSkipEntity.Reason.ILLNESS, DAY.minusDays(6), DAY.minusDays(2));
        WorkoutSessionEntity template = train.createTemplateDay(user,
            train.createMesocycle(user, "Blokk", "archived").getId(), "Push A");

        assertThat(only(StandingType.RECOVERY).headline())
            .isEqualTo("visszatérés a kímélő mód után: 0/2 könnyített edzés kész");
        assertThat(read(StandingType.RECOVERY, DAY.minusDays(20))).as("long before it began").isEmpty();

        train.createWorkoutInstance(user, template, DAY.minusDays(1), "completed");
        assertThat(only(StandingType.RECOVERY).headline())
            .isEqualTo("visszatérés a kímélő mód után: 1/2 könnyített edzés kész");

        train.createWorkoutInstance(user, template, DAY, "completed");
        assertThat(read(StandingType.RECOVERY, DAY)).as("back to normal").isEmpty();
    }

    @Test
    void goalSaysThePlannedPaceAndTheWeek() {
        goals.createGoal(user, "bulk", "archived");
        GoalEntity goal = goals.createGoalFull(user, LocalDate.of(2026, 6, 1), LocalDate.of(2026, 7, 27),
            new GoalPrescriptionJson(null, null, List.of(), null, null), 4, null, null);

        StandingFact fact = only(StandingType.GOAL);

        assertThat(fact.sourceId()).isEqualTo(goal.getId());
        assertThat(fact.headline()).isEqualTo(
            "Nyári cut, fogyás: 84,2 → 80 kg, 2026-06-01 és 2026-07-27 között, most a 2. hét");
        assertThat(fact.detail()).contains("egyenletes haladással ez heti -0,53 kg", "napi 4 étkezés");
        assertThat(only(StandingType.GOAL, LocalDate.of(2026, 5, 20)).headline())
            .as("a goal that has not begun has no week").endsWith("2026-07-27 között, még nem kezdődött el");
    }

    @Test
    void goalWithoutATargetWeightSaysNoPace() {
        goals.createGoal(user, "maintain", "active");

        assertThat(only(StandingType.GOAL).headline())
            .isEqualTo("Nyári cut, súlytartás (recomp: testsúly tartása mellett erő- és izomgyarapodás, hízás "
                + "nélkül): 84,2 kg, 2026-06-01 és 2026-07-27 között, most a 2. hét");
        assertThat(only(StandingType.GOAL).detail()).isEmpty();
    }

    @Test
    void targetsAreTheDaysOwnNumbers() {
        DailyTargets day = fuelDays.dailyTargets(user, DAY);

        StandingFact fact = only(StandingType.TARGETS);

        assertThat(fact.headline())
            .matches("[0-9 ]+ kcal, \\d+ g fehérje, \\d+ g szénhidrát, \\d+ g zsír")
            .endsWith(" kcal, %d g fehérje, %d g szénhidrát, %d g zsír".formatted(day.p(), day.c(), day.f()));
        assertThat(day.c()).as("a swapped number would show").isNotEqualTo(day.f());
    }

    /** Kihagyás S3: on a day of rest the numbers stay out, or the words measure him against them. */
    @Test
    void aSickDayHasNoTargetToMeasureHimBy() {
        recoveries.open(user, PlannedSkipEntity.Reason.STOMACH, DAY, RecoveryPeriodEntity.Estimate.FEW_DAYS);

        StandingFact fact = only(StandingType.TARGETS);

        assertThat(fact.headline()).isEqualTo("ma nincs: kímélő nap, az evést ne mérd semmihez és ne említs hiányt");
    }

    /** On the road the numbers are an estimate. */
    @Test
    void aTravelDaysNumbersAreOnlyForOrientation() {
        recoveries.open(user, PlannedSkipEntity.Reason.TRAVEL, DAY, RecoveryPeriodEntity.Estimate.FEW_DAYS);
        assertThat(only(StandingType.TARGETS).headline()).contains(" kcal, ").endsWith("ne kérd számon)");
    }

    @Test
    void anInjuredDaysNumbersAreNoDeficit() {
        recoveries.open(user, PlannedSkipEntity.Reason.INJURY, DAY, RecoveryPeriodEntity.Estimate.FEW_DAYS);

        assertThat(only(StandingType.TARGETS).headline()).contains(" kcal, ").endsWith("a fehérje a fő cél)");
    }

    @Test
    void seasonSaysItsRulesWithoutTheOldPrefix() {
        UUID owner = seasons.owner("standing-season@mezo.test");
        seasonService.activate(owner, seasonService.create(owner, SeasonFixture.draft()).getId());
        em.flush();

        List<StandingFact> facts = reader(StandingType.SEASON).read(owner, LocalDate.now());

        assertThat(facts.getFirst().headline()).isEqualTo("Őszi évad · 1. hét / 12");
        assertThat(facts.size()).isGreaterThan(2);
        assertThat(facts).allSatisfy(f -> assertThat(f.headline()).doesNotContain("["));
    }

    @Test
    void mesocycleSaysTheWeekOfTheDay() {
        train.createMesocycle(user, "Régi blokk", "archived");
        train.createActiveMeso(user);

        assertThat(only(StandingType.MESOCYCLE).headline())
            .isEqualTo("P1 meso, 6/6. hét (Pull / Push / Legs · 5×/hét)");
        assertThat(only(StandingType.MESOCYCLE, LocalDate.of(2026, 5, 8)).headline()).startsWith("P1 meso, 2/6. hét");
    }

    /** A note to an exercise stays with it from session to session, so it belongs to the plan and not to a day. */
    @Test
    void mesocycleSaysWhatHeNotedToItsExercises() {
        UUID meso = train.createActiveMeso(user).getId();
        UUID push = train.createTemplateDay(user, meso, "Push A").getId();
        train.createExercise(user, push, "Fekvenyomás", 0).setNote("húz a bal vállam,\n szűkebb fogás");
        train.createExercise(user, push, "Tárogatás", 1);
        train.createExercise(user, train.createTemplateDay(user, train.createMesocycle(user, "Régi blokk", "archived")
            .getId(), "Pull").getId(), "Evezés", 0).setNote("régi jegyzet");

        List<StandingFact> facts = read(StandingType.MESOCYCLE, DAY);

        assertThat(facts).hasSize(2);
        assertThat(facts.getLast().headline())
            .isEqualTo("a saját jegyzetei a gyakorlatokhoz: Fekvenyomás „húz a bal vállam, szűkebb fogás”");
    }

    @Test
    void runningBlockIsOnlyThereWhileItRuns() {
        running.createBlockAnchored(user, LocalDate.of(2026, 6, 1), 4, 1, 1, 1, "18:00");

        assertThat(only(StandingType.RUNNING_BLOCK).headline()).isEqualTo("Anchored blokk, 2/4. hét");
        assertThat(read(StandingType.RUNNING_BLOCK, LocalDate.of(2026, 5, 31))).isEmpty();
        assertThat(read(StandingType.RUNNING_BLOCK, LocalDate.of(2026, 6, 29))).isEmpty();
    }

    @Test
    void usualTimesNameTheDaysOfTheGymAndOfEverySport() {
        train.createGymSlot(user, 2, "10:00");
        train.createGymSlot(user, 0, "18:00");
        train.createScheduleSlot(user, 1, "19:30", 90, "training");

        assertThat(only(StandingType.TRAINING_TIMES).headline())
            .isEqualTo("gym: hétfő 18:00, szerda 10:00; röplabda: kedd 19:30");
    }

    @Test
    void protocolNamesWhatHeTakesAndWhen() {
        UUID protocol = protocols.createActiveProtocol(user).getId();
        ProtocolItemEntity evening = protocols.createProtocolItem(user, protocol,
            pantry.createSupplement(user, "Magnézium").getId(), "bedtime", null);
        evening.setDose("400 mg");
        protocols.createProtocolItem(user, protocol, pantry.createSupplement(user, "Pump").getId(),
            "pre_workout", "skip");
        protocols.createProtocolItem(user, protocol, pantry.createSupplement(user, "Kreatin").getId(),
            "post_workout", "breakfast");
        protocols.createProtocolItem(user, protocol, pantry.createSupplement(user, "D-vitamin").getId(), null, null);
        em.flush();

        assertThat(read(StandingType.PROTOCOL, DAY)).extracting(StandingFact::headline).containsExactly(
            "Magnézium, 400 mg, lefekvéskor", "Pump, edzés előtt (pihenőnapon kimarad)",
            "Kreatin, edzés után (pihenőnapon reggelinél)", "D-vitamin");
    }

    @Test
    void medicationSaysTheCycleDayOnlyFromARealDose() {
        UUID medication = medications.createMedication(user).getId();
        assertThat(only(StandingType.MEDICATION).headline()).isEqualTo("Teszt gyógyszer, 6 mg, még nincs rögzített adag");

        doses.createDose(user, medication, DAY.minusDays(3), new BigDecimal("6"));

        assertThat(only(StandingType.MEDICATION).headline()).isEqualTo("Teszt gyógyszer, 6 mg, a ciklus 4. napja (Stabil)");
    }

    @Test
    void sleepGoalSaysTheHoursAndTheTimes() {
        sleepGoals.goal(user, 450, "WAKE", "06:45", 15);

        assertThat(only(StandingType.SLEEP_GOAL).headline()).isEqualTo("7,5 óra, lefekvés 23:15, ébredés 06:45");
    }

    @Test
    void creedIsToldInHisOwnWords() {
        intentions.creed(user, "  Lassan, de minden nap. ");

        assertThat(only(StandingType.CREED).headline()).isEqualTo("„Lassan, de minden nap.”");
    }

    @Test
    void emptiedCreedIsNotQuoted() {
        intentions.creed(user, "   ");

        assertThat(read(StandingType.CREED, DAY)).isEmpty();
    }

    @Test
    void lifeGoalsSayTheirDirectionAndThePillarsOfTheDay() {
        lifeGoals.goal(user, "archived");
        lifeGoals.pillarDay(lifeGoals.sleepPillar(lifeGoals.goal(user, "active")), DAY.minusDays(1), "miss");

        List<StandingFact> facts = read(StandingType.LIFE_GOALS, DAY);

        assertThat(facts.getFirst().headline())
            .matches("Kockahas \\(Egészség\\), [^,]+, aznap 0/1 pillér teljesült");
        assertThat(facts).filteredOn(f -> f.headline().startsWith("Kockahas")).hasSize(1);
        assertThat(facts).extracting(StandingFact::headline).anyMatch(h -> h.startsWith("leggyengébb pillér: Alvás"));
    }

    /** The reader reads outside the caller's transaction, so the day has to be saved for real. */
    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    void capacitySaysHowMuchTheDayTakes() {
        train.createGymSlot(user, DAY.getDayOfWeek().getValue() - 1, "17:30");
        calendar.createEvent(user, DAY, "Megbeszélés", DAY.atTime(8, 0).toInstant(ZoneOffset.UTC),
            DAY.atTime(16, 0).toInstant(ZoneOffset.UTC));

        List<StandingFact> facts = read(StandingType.CAPACITY, DAY);

        assertThat(facts).hasSize(1);
        assertThat(facts.getFirst().headline()).isNotBlank().doesNotContain("[", "ma:")
            .startsWith(capacityDays.history(user, DAY, DAY).getFirst().day().verdict());
        assertThat(facts.getFirst().headline()).as("the day before was empty")
            .isNotEqualTo(read(StandingType.CAPACITY, DAY.minusDays(1)).getFirst().headline());
    }

    private StandingReader reader(StandingType type) {
        return readers.stream().filter(r -> r.type() == type).findFirst().orElseThrow();
    }

    private List<StandingFact> read(StandingType type, LocalDate asOf) {
        return reader(type).read(user, asOf);
    }

    private StandingFact only(StandingType type) {
        return only(type, DAY);
    }

    private StandingFact only(StandingType type, LocalDate asOf) {
        List<StandingFact> facts = read(type, asOf);
        assertThat(facts).as("%s", type).hasSize(1);
        assertThat(facts.getFirst().type()).isEqualTo(type);
        return facts.getFirst();
    }
}
