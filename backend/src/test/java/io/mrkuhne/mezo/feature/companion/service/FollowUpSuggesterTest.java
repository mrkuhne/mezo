package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** mezo-r36n9.18: the follow-up parser keeps at most three clean questions. */
class FollowUpSuggesterTest {

    @Test
    void testParse_shouldReturnAtMostThreeCleanQuestions() {
        String raw = "1. Mit egyek?\n- Mi a holnap?\n\n„Mutasd a keddet”\nMit egyek?\nNegyedik?";

        assertThat(FollowUpSuggester.parse(raw, "eredeti")).containsExactly("Mit egyek?", "Mi a holnap?", "Mutasd a keddet");
    }

    @Test
    void testParse_shouldDropRepeatsOfTheQuestionAndTooLongLines() {
        String raw = "Hogy aludtam?\n" + "x".repeat(81) + "\nMi a holnap?";

        assertThat(FollowUpSuggester.parse(raw, "Hogy aludtam?")).containsExactly("Mi a holnap?");
        assertThat(FollowUpSuggester.parse(null, "q")).isEmpty();
    }
}
