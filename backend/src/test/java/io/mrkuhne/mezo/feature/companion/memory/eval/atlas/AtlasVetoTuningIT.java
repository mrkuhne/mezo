package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.ForgetVetoVectors;
import io.mrkuhne.mezo.feature.companion.service.ForgetVetoVectors.Check;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 4.5 (mezo-r36n9.485.22): the relearn guard on real vectors with the tuned thresholds — a rewording of a
 * forgotten fact is dropped, a correction as close as that is only asked about, a farther rewording is near.
 */
@ActiveProfiles("companion-fake")
@Import(AtlasMemoryScenarioRealVectorsEvalIT.RecordedConfiguration.class)
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.forget-veto-similarity=0.86",
    "mezo.companion.atlas.veto-near-similarity=0.55",
    "mezo.companion.atlas.veto-conflict-guard=true"
})
class AtlasVetoTuningIT extends AbstractIntegrationTest {

    @Autowired private ForgetVetoVectors guard;
    @Autowired private ForgetService forget;
    @Autowired private DatabasePopulator users;

    @Test
    void testCheckSaid_shouldDropARewording_butOnlyAskAboutACorrection() {
        AtlasVectorFixture fixture = AtlasVectorFixture.load();
        for (AtlasThresholdCorpus.Topic topic : AtlasThresholdCorpus.load()) {
            UUID owner = forgotten(topic.base());
            topic.all().stream().skip(1).forEach(said -> {
                double cosine = AtlasVectorFixture.cosine(fixture.get(key(topic.base())), fixture.get(key(said)));
                boolean cue = io.mrkuhne.mezo.feature.companion.service.FactNeighbourLookup
                        .saidDiffers(topic.base(), said);
                Check expected = cosine >= AtlasThresholdsTest.VETO && !cue ? Check.RESTATES
                        : cosine >= AtlasThresholdsTest.NEAR ? Check.NEAR : Check.CLEAR;
                assertThat(guard.checkSaid(owner, said)).as(topic.base() + " / " + said).isEqualTo(expected);
                // what Atlas derives by itself has no such benefit of the doubt
                assertThat(guard.check(owner, said) == Check.RESTATES).as("plain check: " + said)
                        .isEqualTo(cosine >= AtlasThresholdsTest.VETO);
                // a person detail has no „ask him” outcome: it keeps the older, higher threshold
                assertThat(guard.relearnsAboutPerson(owner, said)).as("about a person: " + said)
                        .isEqualTo(cosine >= 0.88);
            });
        }
    }

    /** He forgot two wordings; the sentence differs in number from one only, so it restates the other: dropped. */
    @Test
    void testCheckSaid_shouldDrop_whenOneOfSeveralForgottenTextsHasNoDifference() {
        String said = "Két kutyája van [fake-embed:1 0]";
        assertThat(guard.checkSaid(forgotten("Három kutyája van [fake-embed:1 0]"), said)).isEqualTo(Check.NEAR);
        assertThat(guard.checkSaid(forgotten("Három kutyája van [fake-embed:1 0]", "2 kutyája van [fake-embed:1 0]"),
                said)).isEqualTo(Check.RESTATES);
    }

    private static String key(String text) {
        return io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity.factTextVetoKey(text);
    }

    private UUID forgotten(String... texts) {
        UUID user = users.populateUser("veto-" + UUID.randomUUID() + "@test.local");
        for (String text : texts) {
            forget.vetoFactText(user, text);
        }
        assertThat(guard.embed(user, List.of(texts))).isEqualTo(texts.length);
        return user;
    }
}
