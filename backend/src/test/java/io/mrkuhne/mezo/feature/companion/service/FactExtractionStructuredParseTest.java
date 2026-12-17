package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.FactExtractionService.ExtractedFact;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

/** Atlas 2.1 (mezo-r36n9.485.5): the off prompt is unchanged, and a malformed label never costs the fact. */
class FactExtractionStructuredParseTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 17);

    @Test
    void testSystemPrompt_shouldBeByteIdenticalToThePre21PromptWhileOff() {
        assertThat(FactExtractionService.systemPrompt(false, false, false, TODAY))
                .isEqualTo(FactExtractionService.EXTRACTION_PROMPT);
        assertThat(FactExtractionService.systemPrompt(true, true, false, TODAY))
                .isEqualTo(FactExtractionService.EXTRACTION_PROMPT + FactExtractionService.SUPERSEDE_ADDENDUM
                        + FactExtractionService.USER_ONLY_ADDENDUM);
    }

    @Test
    void testSystemPrompt_shouldAskForTheLabelsWithTodayWhileOn() {
        String prompt = FactExtractionService.systemPrompt(false, false, true, TODAY);

        assertThat(prompt).startsWith(FactExtractionService.EXTRACTION_PROMPT).contains("2026-12-17")
                .doesNotContain("{{MA}}");
    }

    @Test
    void testParse_shouldKeepTheFactWhenALabelIsMalformed() {
        String raw = "Íme: [{\"fact\":\"Hobbiként kerámiázik\",\"category\":\"life\",\"owner\":\"mezo\","
                + "\"subject\":{\"who\":\"me\"},\"modality\":[\"asserted\"],\"confidence\":0.9,\"validFrom\":\"tegnap\"},"
                + "\"nem objektum\",{\"fact\":\"Minden reggel fut\",\"category\":\"train\",\"owner\":\"mocor\"}]";

        List<ExtractedFact> facts = FactExtractionService.parse(JsonMapper.builder().build(), raw);

        assertThat(facts).extracting(ExtractedFact::fact).containsExactly("Hobbiként kerámiázik", "Minden reggel fut");
        assertThat(facts.getFirst().subject()).isNull();
        assertThat(facts.getFirst().modality()).isNull();
        assertThat(facts.getFirst().confidence()).isEqualTo("0.9");
    }

    @Test
    void testParse_shouldDropAnAnswerThatIsNotJson() {
        assertThat(FactExtractionService.parse(JsonMapper.builder().build(), "[nem json")).isEmpty();
        assertThat(FactExtractionService.parse(JsonMapper.builder().build(), "nincs tömb")).isEmpty();
    }

    @Test
    void testGate_shouldReadAnUnknownSubjectAsSelf_butAnUnknownModalityAsNoAssertion() {
        String said = "Hobbiként kerámiázom hétvégente.";
        ExtractedFact unknownSubject = new ExtractedFact("Hobbiként kerámiázik", "life", "mezo", null, "myself",
                "asserted", "explicit", "Hobbiként kerámiázom", "durable", null, null, "none", null, "high");
        ExtractedFact unknownModality = new ExtractedFact("Hobbiként kerámiázik", "life", "mezo", null, "self",
                "speculative", "explicit", "Hobbiként kerámiázom", "durable", null, null, "none", null, "high");

        assertThat(StructuredFactGate.judge(unknownSubject, said, TODAY).kept()).isTrue();
        assertThat(StructuredFactGate.judge(unknownModality, said, TODAY).reason()).isEqualTo("modality");
    }
}
