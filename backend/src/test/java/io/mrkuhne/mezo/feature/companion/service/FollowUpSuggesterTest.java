package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** mezo-r36n9.18, .573: at most two clean questions that presume nothing the turn did not say. */
class FollowUpSuggesterTest {

    @Test
    void testParse_shouldReturnAtMostTwoCleanQuestions() {
        String raw = "1. Mit egyek?\n- Mi a holnap?\n\n„Mutasd a keddet”\nMit egyek?";

        assertThat(FollowUpSuggester.parse(raw, "eredeti", "válasz", 2, 60)).containsExactly("Mit egyek?", "Mi a holnap?");
    }

    @Test
    void testParse_shouldDropRepeatsOfTheQuestionAndTooLongLines() {
        String raw = "Hogy aludtam?\n" + "x".repeat(61) + "\nMi a holnap?";

        assertThat(FollowUpSuggester.parse(raw, "Hogy aludtam?", "válasz", 2, 60)).containsExactly("Mi a holnap?");
        assertThat(FollowUpSuggester.parse(null, "q", "a", 2, 60)).isEmpty();
    }

    @Test
    void testParse_shouldDropNumbersAndPresumptionsTheTurnNeverHad() {
        String raw = "Hogyan javítsak az alvásomon?\nMit egyek hétvégén?\nElég a 9 óra?\nHogy aludtál?\n"
                + "Mikor feküdjek le?";

        assertThat(FollowUpSuggester.parse(raw, "Mennyit aludtam?", "Hét és fél órát.", 2, 60))
                .containsExactly("Mikor feküdjek le?");
    }

    @Test
    void testParse_shouldKeepThem_whenTheTurnSaidSo() {
        String raw = "Hogyan javítsak rajta?\nElég a 9 óra?";

        assertThat(FollowUpSuggester.parse(raw, "Aludtam?", "Rosszul; 9 óra lenne jó, ezen javítani kell.", 2, 60))
                .containsExactly("Hogyan javítsak rajta?", "Elég a 9 óra?");
    }

    /** mezo-r36n9.573: Boop's own closing question came back as the user's button. */
    @Test
    void testWithoutClosingQuestion_shouldDropOnlyTheLastQuestion() {
        assertThat(FollowUpSuggester.withoutClosingQuestion("Mi volt ma? Hét órát aludtál. Mikor kezdesz holnap?"))
                .isEqualTo("Mi volt ma? Hét órát aludtál.");
        assertThat(FollowUpSuggester.withoutClosingQuestion("Hét és fél órát aludtál."))
                .isEqualTo("Hét és fél órát aludtál.");
        assertThat(FollowUpSuggester.withoutClosingQuestion("Hol fáj?")).isEqualTo("Hol fáj?");
        assertThat(FollowUpSuggester.withoutClosingQuestion(null)).isNull();
    }
}
