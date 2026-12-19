package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import org.junit.jupiter.api.Test;

/**
 * Atlas 2.3 follow-up (mezo-r36n9.485.29): an explicit „jegyezd meg” reaches the extraction model, a one-off is not a
 * habit, and without a remember scope the prompt is byte-identical to the one before. Invented examples only.
 */
class FactExtractionRememberPromptTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 19);

    @Test
    void testSystemPrompt_shouldStayByteIdentical_whenThereIsNoRememberScope() {
        for (String none : new String[] {null, "", "   "}) {
            assertThat(FactExtractionService.systemPrompt(true, true, true, TODAY, none))
                    .isEqualTo(FactExtractionService.systemPrompt(true, true, true, TODAY));
            assertThat(FactExtractionService.systemPrompt(false, false, false, TODAY, none))
                    .isEqualTo(FactExtractionService.EXTRACTION_PROMPT);
        }
    }

    @Test
    void testSystemPrompt_shouldNameTheScopeAndAskForEveryOwnClaim_whenTheOwnerAskedToRemember() {
        String prompt = FactExtractionService.systemPrompt(false, true, true, TODAY, "Jegyezd meg, hogy balkezes vagyok.");

        assertThat(prompt).startsWith(FactExtractionService.systemPrompt(false, true, true, TODAY))
                .contains("«Jegyezd meg, hogy balkezes vagyok.»")
                .contains("{{NÉV}}")
                .doesNotContain("{{SCOPE}}");
    }

    @Test
    void testSystemPrompt_shouldCapAVeryLongScope() {
        String prompt = FactExtractionService.systemPrompt(false, false, true, TODAY, "x".repeat(5000));

        assertThat(prompt.length()).isLessThan(FactExtractionService.systemPrompt(false, false, true, TODAY).length()
                + FactExtractionService.REMEMBER_SCOPE_MAX_CHARS + 1500);
    }

    @Test
    void testStructuredAddendum_shouldTellThatAOneOffPlanIsNotAHabit() {
        String prompt = FactExtractionService.systemPrompt(false, false, true, TODAY);

        assertThat(prompt).contains("szerdánként").contains("\"event\"");
        // while structured extraction is off the rule is not there (the off prompt is unchanged)
        assertThat(FactExtractionService.systemPrompt(false, false, false, TODAY)).doesNotContain("szerdánként");
    }
}
