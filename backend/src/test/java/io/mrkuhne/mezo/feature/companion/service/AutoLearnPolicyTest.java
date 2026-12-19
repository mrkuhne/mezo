package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.AutoLearnPolicy.Verdict;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService.ExtractedFact;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.EnumSource;

/**
 * Atlas 2.3 (mezo-r36n9.485.7): which candidate the code may persist without a yes. Labels go through the real
 * {@link StructuredFactGate} first, as in production, so a model label the gate raises is raised here too.
 */
class AutoLearnPolicyTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 18);
    private static final String SAID = "Reggelente hatkor futok a parkban.";

    private static ExtractedFact fact(String category, String owner, String explicitness, String quote,
                                      String duration, String validTo, String sensitivity, String topic,
                                      String confidence) {
        return new ExtractedFact("Reggelente hatkor futok a parkban", category, owner, null, "self", "asserted",
                explicitness, quote, duration, null, validTo, sensitivity, topic, confidence);
    }

    private static ExtractedFact safe() {
        return fact("train", "mocor", "explicit", SAID, "durable", null, "none", "edzes", "high");
    }

    private static StructuredFactGate.StructuredFact gate(ExtractedFact f, String said) {
        StructuredFactGate.Verdict verdict = StructuredFactGate.judge(f, said, TODAY);
        assertThat(verdict.kept()).as("the gate keeps the example").isTrue();
        return verdict.fact();
    }

    private static Verdict auto(ExtractedFact f, String said, MemoryAction action, int before) {
        return AutoLearnPolicy.judge(new AutoLearnPolicy.Input(action, f.category(), gate(f, said), false, true),
                before);
    }

    @Test
    void testAutoLearnPolicy_shouldLearnTheSafestExplicitNewFact() {
        assertThat(auto(safe(), SAID, MemoryAction.CREATE, 0)).isEqualTo(Verdict.AUTO);
    }

    @Test
    void testAutoLearnPolicy_shouldRefuseHealthEvenWhenModelSaysNone() {
        // the model calls it harmless and files it under training — the category alone makes it health
        ExtractedFact knee = new ExtractedFact("Fáj a jobb térdem futás után", "health", "mocor", null, "self",
                "asserted", "explicit", "Fáj a jobb térdem futás után", "durable", null, null, "none", "edzes", "high");
        assertThat(auto(knee, "Fáj a jobb térdem futás után.", MemoryAction.CREATE, 0)).isEqualTo(Verdict.PROPOSE);
        // owner deru (body and wellbeing) raises it too
        ExtractedFact mood = fact("life", "deru", "explicit", SAID, "durable", null, "none", "egyeb", "high");
        assertThat(auto(mood, SAID, MemoryAction.CREATE, 0)).isEqualTo(Verdict.PROPOSE);
    }

    @Test
    void testAutoLearnPolicy_shouldRefuseRelationshipEvenWhenModelSaysNone() {
        String said = "A feleségemmel minden vasárnap kirándulunk.";
        ExtractedFact hike = new ExtractedFact("A feleségemmel minden vasárnap kirándulunk", "life", "mezo", null,
                "self", "asserted", "explicit", said, "durable", null, null, "none", "szabadido", "high");
        assertThat(auto(hike, said, MemoryAction.CREATE, 0)).isEqualTo(Verdict.PROPOSE);
    }

    @ParameterizedTest
    @CsvSource({
        // explicitness, quote, duration, validTo, sensitivity, topic, confidence
        "inferred, '" + SAID + "', durable, , none, edzes, high",          // a guess
        "explicit, Ezt sosem mondtam így, durable, , none, edzes, high",   // the quote is not in the message
        "explicit, , durable, , none, edzes, high",                         // no quote at all
        "explicit, '" + SAID + "', durable, , none, edzes, medium",        // not confident
        "explicit, '" + SAID + "', durable, , none, edzes, ",              // no confidence given
        "explicit, '" + SAID + "', durable, , special, edzes, high",       // special category
        "explicit, '" + SAID + "', durable, , none, kapcsolatok, high",    // relationship topic
        "explicit, '" + SAID + "', durable, , none, egeszseg, high",       // health topic
    })
    void testAutoLearnPolicy_shouldProposeWhenAnyConditionFails(String explicitness, String quote, String duration,
                                                                String validTo, String sensitivity, String topic,
                                                                String confidence) {
        ExtractedFact f = fact("train", "mocor", explicitness, quote, duration, validTo, sensitivity, topic,
                confidence);
        assertThat(auto(f, SAID, MemoryAction.CREATE, 0)).isEqualTo(Verdict.PROPOSE);
    }

    @Test
    void testAutoLearnPolicy_shouldLearnATemporaryFactOnlyWithItsEnd() {
        ExtractedFact withEnd = fact("train", "mocor", "explicit", SAID, "temporary", "2027-01-31", "none", "edzes",
                "high");
        assertThat(auto(withEnd, SAID, MemoryAction.CREATE, 0)).isEqualTo(Verdict.AUTO);
    }

    @ParameterizedTest
    @EnumSource(value = MemoryAction.class, names = "CREATE", mode = EnumSource.Mode.EXCLUDE)
    void testAutoLearnPolicy_shouldNeverActOnAnythingButANewFact(MemoryAction action) {
        // SUPERSEDE / CORRECT / REFINE / ARCHIVE change knowledge he already has; REQUEST_CONFIRMATION is unsure
        assertThat(auto(safe(), SAID, action, 0)).isEqualTo(Verdict.PROPOSE);
    }

    @Test
    void testAutoLearnPolicy_shouldStopAtThreePerTurn() {
        assertThat(auto(safe(), SAID, MemoryAction.CREATE, AutoLearnPolicy.MAX_AUTO_PER_TURN - 1))
                .isEqualTo(Verdict.AUTO);
        assertThat(auto(safe(), SAID, MemoryAction.CREATE, AutoLearnPolicy.MAX_AUTO_PER_TURN))
                .isEqualTo(Verdict.PROPOSE);
    }

    @Test
    void testAutoLearnPolicy_shouldNeverAutoLearnFromAReplayedJob() {
        // Atlas 2.4 ripple: a late replay may decide against knowledge a newer turn already changed
        Verdict verdict = AutoLearnPolicy.judge(new AutoLearnPolicy.Input(MemoryAction.CREATE, "train",
                gate(safe(), SAID), false, false), 0);
        assertThat(verdict).isEqualTo(Verdict.PROPOSE);
    }

    @Test
    void testAutoLearnPolicy_shouldRememberHealthInferredAndUnsureWhenAsked() {
        // „jegyezd meg” is the consent: health, a guess, low confidence — all kept, and on a replay too
        ExtractedFact knee = new ExtractedFact("Fáj a jobb térdem futás után", "health", "deru", null, "self",
                "asserted", "inferred", null, "durable", null, null, "health", "egeszseg", "low");
        StructuredFactGate.StructuredFact label = gate(knee, "Jegyezd meg: fáj a térdem.");
        assertThat(AutoLearnPolicy.judge(new AutoLearnPolicy.Input(MemoryAction.CREATE, "health", label, true, false),
                AutoLearnPolicy.MAX_AUTO_PER_TURN)).isEqualTo(Verdict.REMEMBER);
    }

    @ParameterizedTest
    @EnumSource(value = MemoryAction.class, names = "CREATE", mode = EnumSource.Mode.EXCLUDE)
    void testAutoLearnPolicy_shouldKeepChangesAsProposalsEvenWhenAsked(MemoryAction action) {
        // undoing a remembered change could not bring the old fact back — a change still waits for a yes
        assertThat(AutoLearnPolicy.judge(new AutoLearnPolicy.Input(action, "train", gate(safe(), SAID), true, true), 0))
                .isEqualTo(Verdict.PROPOSE);
    }

    @Test
    void testAutoLearnPolicy_shouldProposeWithoutStructuredLabels() {
        assertThat(AutoLearnPolicy.judge(new AutoLearnPolicy.Input(MemoryAction.CREATE, "train", null, true, true), 0))
                .isEqualTo(Verdict.PROPOSE);
    }

    // --- B1/B2 -----------------------------------------------------------------------------------------------

    @Test
    void testRememberScope_shouldCoverOnlyFactsQuotedInsideTheRequest() {
        String said = "Jegyezd meg, hogy kedden edzek. Amúgy cukorbeteg vagyok.";
        String scope = RememberIntent.scope(said);
        ExtractedFact tuesday = fact("train", "mocor", "explicit", "kedden edzek", "durable", null, "none", "edzes", "high");
        ExtractedFact diabetes = fact("life", "deru", "explicit", "cukorbeteg vagyok", "durable", null, "health",
                "egeszseg", "high");

        assertThat(AutoLearnPolicy.inScope(gate(tuesday, said), scope)).isTrue();
        assertThat(AutoLearnPolicy.inScope(gate(diabetes, said), scope)).isFalse();
        // an unverified quote never counts as pointed at
        ExtractedFact guessed = fact("train", "mocor", "inferred", "mindig szerdán úszom", "durable", null, "none",
                "edzes", "high");
        assertThat(AutoLearnPolicy.inScope(gate(guessed, said), scope)).isFalse();
        assertThat(AutoLearnPolicy.inScope(gate(tuesday, said), null)).isFalse();
    }

    @Test
    void testAutoLearnPolicy_shouldNeverAutoLearnAFactWithoutASensitivityLabel() {
        ExtractedFact missing = fact("train", "mocor", "explicit", SAID, "durable", null, null, "edzes", "high");
        assertThat(auto(missing, SAID, MemoryAction.CREATE, 0)).isEqualTo(Verdict.PROPOSE);
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "Laktózérzékeny vagyok.|laktózérzékeny vagyok|fuel|none",
        "Altatót szedek.|altatót szedek|life|none",
        "I have celiac disease.|I have celiac disease|life|none",
        "Cukorbeteg vagyok.|cukorbeteg vagyok|life|none",
    })
    void testAutoLearnPolicy_shouldProposeAHealthFactTheModelLabelledHarmless(String said, String quote,
                                                                           String category, String sensitivity) {
        ExtractedFact f = new ExtractedFact(said, category, "mocor", null, "self", "asserted", "explicit", quote,
                "durable", null, null, sensitivity, "etkezes", "high");
        assertThat(auto(f, said, MemoryAction.CREATE, 0)).isEqualTo(Verdict.PROPOSE);
    }

    @Test
    void testAutoLearnPolicy_shouldStillAutoLearnAnOrdinaryTrainingFact() {
        ExtractedFact f = new ExtractedFact("Kedden és csütörtökön edzek", "train", "mocor", null, "self", "asserted",
                "explicit", "Kedden és csütörtökön edzek", "durable", null, null, "none", "edzes", "high");
        assertThat(auto(f, "Kedden és csütörtökön edzek.", MemoryAction.CREATE, 0)).isEqualTo(Verdict.AUTO);
    }
}
