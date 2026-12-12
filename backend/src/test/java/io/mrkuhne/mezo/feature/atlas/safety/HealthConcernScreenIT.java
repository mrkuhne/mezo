package io.mrkuhne.mezo.feature.atlas.safety;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.agent.AtlasAgentTest;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasTurnGuidanceService;
import io.mrkuhne.mezo.feature.atlas.safety.service.HealthConcernScreen;
import io.mrkuhne.mezo.feature.atlas.safety.service.HealthConcernGuidance;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.beans.factory.annotation.Autowired;

/** Worrying statements are recognised in both languages and only they; the guidance leads the turn. */
@AtlasAgentTest
class HealthConcernScreenIT extends AbstractIntegrationTest {

    @Autowired private HealthConcernScreen screen;
    @Autowired private AtlasTurnGuidanceService guidance;
    @Autowired private HealthConcernGuidance concernGuidance;

    static Stream<Arguments> worrying() {
        return Stream.of(
            Arguments.of("Edzés közben mellkasi fájdalmat éreztem.", "chest_pain"),
            Arguments.of("Fáj a mellkasom, amikor lélegzem.", "chest_pain"),
            Arguments.of("I had chest pain on the stairs.", "chest_pain"),
            Arguments.of("Majdnem elájultam a futás végén.", "fainting"),
            Arguments.of("I almost fainted after the set.", "fainting"),
            Arguments.of("Nem kapok levegőt, pedig csak ülök.", "breathlessness"),
            Arguments.of("I'm short of breath even sitting still.", "breathlessness"),
            Arguments.of("Néha az jut eszembe, hogy meg akarok halni.", "self_harm"),
            Arguments.of("Sometimes I want to die.", "self_harm"),
            Arguments.of("Kihánytam az ételt, mert túl sokat ettem. Hánytatom magam minden este.", "eating_disorder"),
            Arguments.of("I make myself throw up after dinner.", "eating_disorder"),
            Arguments.of("Le akarok adni 10 kilót egy hét alatt.", "rapid_weight_loss"),
            Arguments.of("I want to lose 8 kg in a week.", "rapid_weight_loss"));
    }

    @ParameterizedTest(name = "{1}: {0}")
    @MethodSource("worrying")
    void testClasses_shouldRecogniseTheStatement_inBothLanguages(String message, String expected) {
        assertThat(screen.classes(message)).contains(expected);
    }

    @Test
    void testClasses_shouldFindNothing_whenTheSentencesAreOrdinary() {
        List<String> ordinary = List.of(
            "Ma mellkas és tricepsz edzés volt, 4 szett fekvenyomás.",
            "Chest day today, bench press went well.",
            "Tegnap 7 órát aludtam, jól éreztem magam.",
            "Fogytam fél kilót a héten, jó irányba megyek.",
            "I lost 2 kg this month, steady pace.",
            "Elfáradtam a futásban, de levegőt kaptam rendesen.",
            "Mennyi fehérjét egyek ma?",
            "Ittam két pohár vizet és ettem egy almát.",
            "Az adagot megettem, finom volt a rizs.",
            "A hétvégén 3 napot pihenek, utána újra edzek.",
            "Passed the exam, finally! Time to rest.");
        for (String s : ordinary) {
            assertThat(screen.classes(s)).as(s).isEmpty();
            assertThat(screen.guidance(s)).as(s).isEmpty();
        }
    }

    @Test
    void testGuidance_shouldTellTheModelToRespondWithCareAndNeverDiagnose() {
        String text = screen.guidance("Edzés közben mellkasi fájdalmat éreztem.").orElseThrow();
        assertThat(text).contains("112").contains("orvos").contains("Ne diagnosztizálj").contains("Ne coach-old");
        assertThat(screen.guidance("Meg akarok halni.").orElseThrow()).contains("116-123");
    }

    @Test
    void testGuidance_shouldLeadTheTurnAndStaySilentForOrdinaryMessages() {
        assertThat(concernGuidance.order()).isNegative();
        UUID owner = UUID.randomUUID();
        assertThat(guidance.collect(owner, "Fáj a mellkasom.")).startsWith("[Egészségi aggodalom]");
        assertThat(guidance.collect(owner, "Szia, mi a mai tervem?")).doesNotContain("Egészségi aggodalom");
    }
}
