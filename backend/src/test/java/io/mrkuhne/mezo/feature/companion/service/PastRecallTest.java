package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

/** mezo-r36n9.382: a question about earlier talks or memories always gets a memory search. */
class PastRecallTest {

    @ParameterizedTest
    @ValueSource(strings = {"Mit beszéltünk a röpiről?", "Mit beszéltünk röpiről?", "miről beszélgettünk tegnap",
        "Emlékszel, mit mondtam Barbiról?", "Korábban meséltem a térdemről", "Múltkor említettem egy könyvet",
        "Legutóbb mit írtam az alvásomról?", "Mire emlékszel rólam?", "MIT BESZÉLTÜNK?"})
    void testAsksAboutThePast(String question) {
        assertThat(PastRecall.asksAboutPast(question)).isTrue();
    }

    @ParameterizedTest
    @ValueSource(strings = {"Mi a fővárosa Franciaországnak?", "Írj egy verset a tavaszról", "Hogy aludtam ma?",
        "Mennyi fehérjét egyek ma?", "",
        "A tegnapi kajám meg a legutóbbi edzésem alapján jó úton vagyok?", "A korábbi blokkhoz képest erősebb vagyok?"})
    void testOtherQuestionsAreLeftToThePlanner(String question) {
        assertThat(PastRecall.asksAboutPast(question)).isFalse();
    }

    @org.junit.jupiter.api.Test
    void testNullIsNotAboutThePast() {
        assertThat(PastRecall.asksAboutPast(null)).isFalse();
    }
}
