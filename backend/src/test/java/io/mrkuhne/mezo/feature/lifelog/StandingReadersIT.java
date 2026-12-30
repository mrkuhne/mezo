package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.fuel.entity.ProtocolItemEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.nutrition.service.NovaRule;
import io.mrkuhne.mezo.feature.nutrition.service.Sensitivity;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityLevel;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityProfile;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityService;
import io.mrkuhne.mezo.feature.season.SeasonFixture;
import io.mrkuhne.mezo.feature.season.service.SeasonService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.BiometricProfilePopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.support.populator.LifeGoalPopulator;
import io.mrkuhne.mezo.support.populator.MedicationDosePopulator;
import io.mrkuhne.mezo.support.populator.MedicationPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.ProtocolPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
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
    @Autowired private SeasonFixture seasons;
    @Autowired private SeasonService seasonService;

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
        StandingFact fact = only(StandingType.TARGETS);

        assertThat(fact.headline())
            .matches("[0-9 ]+ kcal, \\d+ g fehérje, \\d+ g szénhidrát, \\d+ g zsír");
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

    @Test
    void runningBlockIsOnlyThereWhileItRuns() {
        running.createBlockAnchored(user, LocalDate.of(2026, 6, 1), 4, 1, 1, 1, "18:00");

        assertThat(only(StandingType.RUNNING_BLOCK).headline()).isEqualTo("Anchored blokk, 2/4. hét");
        assertThat(read(StandingType.RUNNING_BLOCK, LocalDate.of(2026, 5, 31))).isEmpty();
        assertThat(read(StandingType.RUNNING_BLOCK, LocalDate.of(2026, 6, 29))).isEmpty();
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
    void lifeGoalsSayTheirDirectionAndThePillarsOfTheDay() {
        lifeGoals.goal(user, "archived");
        lifeGoals.sleepPillar(lifeGoals.goal(user, "active"));

        List<StandingFact> facts = read(StandingType.LIFE_GOALS, DAY);

        assertThat(facts.getFirst().headline())
            .matches("Kockahas \\(Egészség\\), [^,]+, aznap 0/1 pillér teljesült");
        assertThat(facts).filteredOn(f -> f.headline().startsWith("Kockahas")).hasSize(1);
    }

    @Test
    void capacitySaysHowMuchTheDayTakes() {
        train.createGymSlot(user, DAY.getDayOfWeek().getValue() - 1, "17:30");

        List<StandingFact> facts = read(StandingType.CAPACITY, DAY);

        assertThat(facts).hasSize(1);
        assertThat(facts.getFirst().headline()).isNotBlank().doesNotContain("[", "ma:");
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
