package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.LocalDate;
import java.util.EnumSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Stream;
import org.junit.jupiter.api.DynamicTest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

/**
 * What a message, an advice, a prediction, a challenge and an experiment know of him comes from the common source
 * (mezo-r36n9.585, Task 15): every kind he can log and everything that holds for longer than a day reaches them, except
 * what their own profile leaves out by name. A kind added later joins these tests by itself.
 */
@Transactional
@Import(FactSamples.class)
class FeedPromptParityIT extends AbstractIntegrationTest {

    /** Kinds whose line is his own sentence: a message Atlas starts tells it only as far as the sensitivity gate lets it. */
    private static final Set<FactType> OWN_WORDS = EnumSet.of(FactType.DECISION, FactType.INTENTION);

    @Autowired private FactSamples samples;
    @Autowired private LifeContext lifeContext;
    @Autowired private ContextSnapshotAssembler snapshot;
    @Autowired private TrainPopulator train;
    @Autowired private JdbcTemplate jdbc;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);

    @TestFactory
    Stream<DynamicTest> everyKindHeLogsReachesTheMessages() {
        return EnumSet.complementOf(EnumSet.of(FactType.MENTION)).stream()
            .map(type -> DynamicTest.dynamicTest(type.name(), () -> {
                UUID user = samples.owner();
                samples.facts(today).get(type).accept(user);
                timetableFromEarlier();
                List<LifeFact> logged = lifeContext.facts(user, EnumSet.of(type), today, today);
                assertThat(logged).isNotEmpty();

                String text = snapshot.render(AiFeature.MESSAGE, user, today);

                assertThat(text).contains(OWN_WORDS.contains(type) ? today + ", " : logged.getFirst().headline());
            }));
    }

    @TestFactory
    Stream<DynamicTest> whatHoldsForLongerReachesTheMessages() {
        return EnumSet.allOf(StandingType.class).stream().map(type -> DynamicTest.dynamicTest(type.name(), () -> {
            UUID user = samples.owner();
            samples.standing(today).get(StandingType.PROFILE).accept(user);
            samples.standing(today).get(StandingType.SEASON).accept(user);
            if (type != StandingType.PROFILE && type != StandingType.SEASON) {
                samples.standing(today).get(type).accept(user);
            }

            assertThat(snapshot.render(AiFeature.MESSAGE, user, today)).contains("\n- " + type.label() + ": ");
        }));
    }

    @Test
    void theMorningTextHasNeitherTheNightNorTheScales() {
        UUID user = samples.owner();
        Stream.of(FactType.SLEEP, FactType.WEIGHT, FactType.MEAL)
            .forEach(type -> samples.facts(today).get(type).accept(user));
        samples.standing(today).get(StandingType.WEIGHT_TREND).accept(user);

        assertThat(snapshot.renderWithoutBiometrics(user, today)).contains("fehérje")
            .doesNotContain("Alvás", "81,2", "83,1", StandingType.WEIGHT_TREND.label());
        assertThat(snapshot.render(AiFeature.MESSAGE, user, today)).contains("Alvás", "81,2 kg", "súlytrend");
    }

    @TestFactory
    Stream<DynamicTest> hisPeopleNeverComeUpByThemselves() {
        return Stream.of(AiFeature.MESSAGE, AiFeature.ADVICE, AiFeature.TEAM_CHAT, AiFeature.PREDICTION,
            AiFeature.CHALLENGE, AiFeature.EXPERIMENT).map(feature -> DynamicTest.dynamicTest(feature.name(), () -> {
                UUID user = samples.owner();
                samples.facts(today).get(FactType.MENTION).accept(user);

                assertThat(snapshot.render(feature, user, today)).doesNotContain("Anna", "[Emberek]");
                assertThat(snapshot.render(AiFeature.CHAT, user, today, OpenAreas.ALL)).contains("[Emberek]", "Anna");
            }));
    }

    @TestFactory
    Stream<DynamicTest> theOffersSeeTheWeekAhead() {
        return Stream.of(AiFeature.PREDICTION, AiFeature.CHALLENGE, AiFeature.EXPERIMENT)
            .map(feature -> DynamicTest.dynamicTest(feature.name(), () -> {
                UUID user = samples.owner();
                train.createSportEvent(user, today.plusDays(5), "18:15", 45);

                assertThat(snapshot.render(feature, user, today)).contains("18:15 Terv: egyszeri sportesemény");
            }));
    }

    @Test
    void theStandingTextHasNothingOfTheDiary() {
        UUID user = samples.owner();
        samples.standing(today).get(StandingType.PROFILE).accept(user);
        samples.standing(today).get(StandingType.SEASON).accept(user);
        samples.standing(today).get(StandingType.MESOCYCLE).accept(user);
        samples.standing(today).get(StandingType.MEDICATION).accept(user);
        samples.standing(today).get(StandingType.LIFE_GOALS).accept(user);
        samples.facts(today).get(FactType.MEAL).accept(user);

        assertThat(snapshot.standing(user, today)).contains("- profil: ", "- testsúlycél: ", "- évad: ",
                "- edzésblokk: ", "- gyógyszer: ")
            .doesNotContain("Csirkemell", "fehérje 40", "AKTUÁLIS ÁLLAPOT", "[Mai üzemanyag]", "- életcélok: ",
                "- napi teherbírás: ");
    }

    @Test
    void theRecoveryIsAmongWhatHolds() {
        UUID user = samples.owner();
        assertThat(snapshot.standing(user, today)).doesNotContain("- kímélő mód: ");

        samples.standing(today).get(StandingType.RECOVERY).accept(user);

        assertThat(snapshot.standing(user, today)).contains("- kímélő mód: ", "ne sürgesd az edzést");
    }

    /** The sample timetable is made now; a plan is told only for the days it existed on. */
    private void timetableFromEarlier() {
        jdbc.update("update sport_schedule_slot set created_at = created_at - interval '30 days'");
    }
}
