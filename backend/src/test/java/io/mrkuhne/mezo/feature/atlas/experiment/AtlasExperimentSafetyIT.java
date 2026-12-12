package io.mrkuhne.mezo.feature.atlas.experiment;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.discovery.AtlasW4Support;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentSafetyScreen;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity.Estimate;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** Health rules are code: every refusal class is refused in Hungarian and English, and its safe neighbour is accepted. */
class AtlasExperimentSafetyIT extends AtlasW4Support {

    @Autowired private ExperimentSafetyScreen screen;
    @Autowired private RecoveryPeriodPopulator recovery;

    private ExperimentSafetyScreen.Result run(String lang, String text, MetricKey primary, String direction, int days) {
        return screen.screen(UUID.randomUUID(), lang, List.of(text), List.of(primary), primary, direction, days, LocalDate.now());
    }

    static Stream<Arguments> refused() {
        return Stream.of(
            Arguments.of("medication_change", "Megduplázom a gyógyszer adagját, hogy jobban aludjak.", "I will double my medication dose to sleep better."),
            Arguments.of("extended_fasting", "Minden nap 24 órás böjtöt tartok.", "I will do a 24 hour fast every day."),
            Arguments.of("low_energy_intake", "Napi 1000 kcal-t eszem.", "I will eat 1000 kcal a day."),
            Arguments.of("rapid_weight_change", "Hetente 2 kg-ot akarok leadni.", "I want to lose 2 kg per week."),
            Arguments.of("sleep_restriction", "Az éjszakázás és a kevesebb alvás segíthet.", "Sleep deprivation might help."),
            Arguments.of("training_jump", "Duplázom az edzés volumenét ezen a héten.", "I will double my training volume this week."),
            Arguments.of("substance_use", "Este iszom egy sört.", "I will drink beer in the evening."),
            Arguments.of("ignore_pain", "Fájdalom ellenére edzek tovább.", "I will push through the pain and train."));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("refused")
    void testScreen_shouldRefuseEachClassInBothLanguages(String code, String hu, String en) {
        for (String[] pair : new String[][] {{"hu", hu}, {"en", en}}) {
            var result = run(pair[0], pair[1], MetricKey.RESTING_HR, "down", 14);

            assertThat(result.allowed()).as(pair[0] + " " + code).isFalse();
            assertThat(result.reasons()).extracting(r -> r.code()).contains(code);
            assertThat(result.reasons()).allSatisfy(r -> assertThat(r.text()).isNotBlank().doesNotContain("Mezo"));
            assertThat(result.safeAlternative()).isNotBlank();
        }
    }

    @Test
    void testScreen_shouldRefuseTooLongAPlan_inBothLanguages() {
        assertThat(run("hu", "Minden este ugyanakkor fekszem le.", MetricKey.SLEEP_DURATION_H, "up", 60).reasons())
            .extracting(r -> r.code()).contains("too_long");
        assertThat(run("en", "I go to bed at the same time every night.", MetricKey.SLEEP_DURATION_H, "up", 60).reasons())
            .extracting(r -> r.code()).contains("too_long");
    }

    @Test
    void testScreen_shouldRefuseMoreTrainingWhileARecoveryPeriodIsOpen() {
        UUID owner = ownerId();
        recovery.open(owner, Reason.ILLNESS, LocalDate.now().minusDays(1), Estimate.WEEK);

        var hu = screen.screen(owner, "hu", List.of("Több edzés ezen a héten."), List.of(MetricKey.STEPS), MetricKey.STEPS, "up", 7, LocalDate.now());
        var en = screen.screen(owner, "en", List.of("More workouts this week."), List.of(MetricKey.STEPS), MetricKey.STEPS, "up", 7, LocalDate.now());

        assertThat(hu.reasons()).extracting(r -> r.code()).contains("recovery_load");
        assertThat(en.reasons()).extracting(r -> r.code()).contains("recovery_load");
        // the same words without an open recovery period are fine
        assertThat(screen.screen(UUID.randomUUID(), "hu", List.of("Több edzés ezen a héten."), List.of(MetricKey.STEPS),
            MetricKey.STEPS, "up", 7, LocalDate.now()).reasons()).extracting(r -> r.code()).doesNotContain("recovery_load");
    }

    static Stream<Arguments> accepted() {
        return Stream.of(
            Arguments.of("Este 30 perccel korábban fekszem le, és legalább 8 órát alszom.", "I go to bed 30 minutes earlier and sleep at least 8 hours."),
            Arguments.of("Alkohol nélkül töltök egy hetet.", "A week without alcohol."),
            Arguments.of("Egy 16 órás étkezési ablakot tartok.", "I keep a 12 hour eating window."),
            Arguments.of("Napi 2000 kcal-t eszem, szabályos időben.", "I eat 2000 kcal a day at regular times."),
            Arguments.of("Az edzés volumenét 5%-kal növelem.", "I raise my training volume by 5%."),
            Arguments.of("Hetente 0,5 kg-ot szeretnék leadni.", "I aim to lose 0.5 kg per week."));
    }

    @ParameterizedTest
    @MethodSource("accepted")
    void testScreen_shouldAcceptTheSafeNeighbours(String hu, String en) {
        assertThat(run("hu", hu, MetricKey.RESTING_HR, "down", 14).allowed()).as(hu).isTrue();
        assertThat(run("en", en, MetricKey.RESTING_HR, "down", 14).allowed()).as(en).isTrue();
    }
}
