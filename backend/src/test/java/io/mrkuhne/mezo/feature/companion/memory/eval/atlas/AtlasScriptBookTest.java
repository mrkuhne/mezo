package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** Atlas 1.2: the scripted extractor names a replaced fact by the label the extraction call offered. */
class AtlasScriptBookTest {

    private static final String ITEM = "{\"fact\":\"Vegetarian\",\"category\":\"fuel\",\"replaces\":\"@@Loves beef stew\"}";

    @Test
    void testResolveReplaces_shouldUseTheOfferedLabel() {
        String transcript = "Te: I'm vegetarian now.\nBoop: ok\n\n[JELENLEGI TÉNYEK]\nF1: Does pottery\nF2: Loves beef stew\n";

        assertThat(AtlasScriptBook.resolveReplaces(ITEM, transcript))
                .isEqualTo("{\"fact\":\"Vegetarian\",\"category\":\"fuel\",\"replaces\":\"F2\"}");
    }

    @Test
    void testResolveReplaces_shouldDropTheField_whenNothingWasOffered() {
        assertThat(AtlasScriptBook.resolveReplaces(ITEM, "Te: I'm vegetarian now.\nBoop: ok"))
                .isEqualTo("{\"fact\":\"Vegetarian\",\"category\":\"fuel\"}");
    }
}
