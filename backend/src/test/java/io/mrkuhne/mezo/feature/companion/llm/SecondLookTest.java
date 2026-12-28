package io.mrkuhne.mezo.feature.companion.llm;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** What the second look may do to a finished text (mezo-r36n9.573): swap the named passage, and nothing else. */
class SecondLookTest {

    private static final String TEXT = "Ma pihenőnap van. A bal vállad fájt. Pihenj este.";

    private static String swap(String old, String fresh) {
        return "{\"cserek\":[{\"miert\":\"m\",\"regi\":\"" + old + "\",\"uj\":\"" + fresh + "\"}]}";
    }

    @Test
    void testApply_shouldSwapOnlyTheNamedPassage() {
        assertThat(SecondLook.apply(TEXT, swap("A bal vállad", "A vállad")))
            .isEqualTo("Ma pihenőnap van. A vállad fájt. Pihenj este.");
    }

    @Test
    void testApply_shouldLeaveOneSpace_whenASentenceIsTakenOut() {
        assertThat(SecondLook.apply(TEXT, swap("A bal vállad fájt.", "")))
            .isEqualTo("Ma pihenőnap van. Pihenj este.");
    }

    @Test
    void testApply_shouldKeepTheText_whenThereIsNothingToSwap() {
        assertThat(SecondLook.apply(TEXT, "{\"cserek\":[]}")).isEqualTo(TEXT);
        assertThat(SecondLook.apply(TEXT, "{}")).isEqualTo(TEXT);
    }

    @Test
    void testApply_shouldSkipTheSwap_whenThePassageIsMissingOrNotUnique() {
        assertThat(SecondLook.apply(TEXT, swap("A jobb vállad", "A vállad"))).isEqualTo(TEXT);
        assertThat(SecondLook.apply("Ma jó. Ma jó.", swap("Ma jó.", "Ma rossz."))).isEqualTo("Ma jó. Ma jó.");
    }

    @Test
    void testApply_shouldKeepTheText_whenTheSwapsWouldTakeMostOfIt() {
        assertThat(SecondLook.apply(TEXT, swap("Ma pihenőnap van. A bal vállad fájt.", ""))).isEqualTo(TEXT);
    }

    @Test
    void testApply_shouldKeepTheJsonReadable_whenTheTextIsJson() {
        String json = "{\"title\":\"Este\",\"body\":\"A bal vállad fájt. Pihenj ma este sokat.\"}";

        assertThat(SecondLook.apply(json, swap("A bal vállad", "A vállad")))
            .isEqualTo("{\"title\":\"Este\",\"body\":\"A vállad fájt. Pihenj ma este sokat.\"}");
        assertThat(SecondLook.apply(json, swap("A bal vállad", "A \\\"rossz\\\" vállad"))).isEqualTo(json);
        assertThat(SecondLook.apply(json, swap("Este", ""))).isEqualTo(json);
    }

    @Test
    void testApply_shouldLeaveKeysCodesAndNumbers_whenTheJsonStandsAfterProse() {
        String text = "Íme:\n{\"kind\":\"win\",\"delta\":2,\"body\":\"Két napja jól alszol, szép.\"}";

        assertThat(SecondLook.apply(text, swap("Két napja jól", "Tegnap jól")))
            .isEqualTo("Íme:\n{\"kind\":\"win\",\"delta\":2,\"body\":\"Tegnap jól alszol, szép.\"}");
        assertThat(SecondLook.apply(text, swap("win", "key"))).isEqualTo(text);
        assertThat(SecondLook.apply(text, swap("delta", "valtozas"))).isEqualTo(text);
        assertThat(SecondLook.apply(text, swap("2", "5"))).isEqualTo(text);
    }

    /** A damaged JSON is repaired by its caller; swapping in it unguarded could lose the whole answer. */
    @Test
    void testApply_shouldLeaveDamagedJsonAlone() {
        String text = "{\"summary\":\"Sok benne a cukor. Jó reggeli.\",\"code\":\"sugar\"";
        String answer = "{\"cserek\":[{\"regi\":\"Sok benne a cukor.\",\"uj\":\"Kevés benne a \\\"cukor\\\".\"}]}";

        assertThat(SecondLook.apply(text, answer)).isEqualTo(text);
        assertThat(SecondLook.apply("```json\n" + text, answer)).isEqualTo("```json\n" + text);
    }
}
