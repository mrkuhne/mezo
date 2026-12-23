package io.mrkuhne.mezo.feature.companion.context;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

/** Atlas 4.1 (mezo-r36n9.485.12): the depth of a question, decided by code from the sentence and the answer mode. */
class ContextPlanTest {

    @ParameterizedTest
    @ValueSource(strings = {"Szia!", "Köszönöm.", "ok", "Jó reggelt!", "Hello",
        "Hi!", "Hey there", "Thanks!", "Thank you.", "Good morning!", "Köszönöm szépen!", "Jó éjszakát!"})
    void testDepth_shouldBeNone_whenSmallTalk(String question) {
        assertThat(ContextPlan.depth(question, AnswerMode.ADAPTIVE)).isEqualTo(ContextDepth.NONE);
        assertThat(ContextPlan.depth(question, AnswerMode.THINKING)).isEqualTo(ContextDepth.NONE);
    }

    @ParameterizedTest
    @ValueSource(strings = {
        "Foglald össze az elmúlt hónapomat!", "Mit tudsz rólam?", "Mit beszéltünk a röpiről?",
        "Emlékszel, mit meséltem a testvéremről?", "Hogy alakult az alvásom idén?", "Milyen volt a tavalyi nyaram?",
        "Adj egy áttekintést a formámról", "Mi változott az utóbbi hetekben?", "Tekints vissza az évemre!",
        "What do you know about me?", "Summarise my last month", "How has my sleep been this year?",
        "What did we talk about yesterday?", "Do you remember my trip?", "Give me an overview of my training",
        "Tell me everything about me", "What changed over the past few weeks?",
        "How did I sleep over the last 3 months?", "What did I do in the last three months?", "My past two years"})
    void testDepth_shouldBeWide_whenBroadOrAboutThePast(String question) {
        assertThat(ContextPlan.depth(question, AnswerMode.ADAPTIVE)).isEqualTo(ContextDepth.WIDE);
        assertThat(ContextPlan.depth(question, AnswerMode.FAST)).isEqualTo(ContextDepth.WIDE);
    }

    /** False friends: words that look like a period, a recall or a summary but ask for one thing. */
    @ParameterizedTest
    @ValueSource(strings = {
        "Mit egyek vacsorára?", "Mit csináljak holnap?", "Emlékeztess holnap a gyógyszerre!",
        "Mit tervezzek jövő hónapra?", "Fontos az identitás?", "Mit tudsz a kreatinról?", "Mire figyeljek a héten?",
        "What should I eat tonight?", "Remember that I like tea", "How do I wake up earlier?",
        "What should I plan for next month?", "Is identity important?", "What do you know about creatine?",
        "Hi, what should I eat?", "What did I lift in the last three sets?"})
    void testDepth_shouldBeNormal_whenOneThingIsAsked(String question) {
        assertThat(ContextPlan.depth(question, AnswerMode.ADAPTIVE)).isEqualTo(ContextDepth.NORMAL);
    }

    @Test
    void testDepth_shouldBeWide_whenDeepModeChosen() {
        assertThat(ContextPlan.depth("Mit egyek vacsorára?", AnswerMode.THINKING)).isEqualTo(ContextDepth.WIDE);
    }

    @Test
    void testDepth_shouldBeNormal_whenQuestionMissing() {
        assertThat(ContextPlan.depth(null, null)).isEqualTo(ContextDepth.NORMAL);
    }
}
