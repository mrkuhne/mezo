package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.315: snippet window and highlight offsets. */
class ChatSearchSnippetTest {

    static String at(ChatSearchSnippet.Snippet s, int i) {
        List<Integer> r = s.highlights().get(i);
        return s.text().substring(r.get(0), r.get(1));
    }

    @Test
    void testAround_shouldHighlightFragmentInsideWord_withAccentsFolded() {
        var s = ChatSearchSnippet.around("A térdemre figyelve rövidebb lépéssel csinálnám.", "TERDEM");
        assertThat(s.text()).isEqualTo("A térdemre figyelve rövidebb lépéssel csinálnám.");
        assertThat(at(s, 0)).isEqualTo("térdem");
    }

    @Test
    void testAround_shouldTrimLongTextWithEllipses_andKeepOffsetsRight() {
        String filler = "ő".repeat(10) + " " + "lorem ipsum dolor sit amet ".repeat(6);
        var s = ChatSearchSnippet.around(filler + "itt fáj a térdem nagyon " + filler, "térdem");
        assertThat(s.text()).startsWith("…").endsWith("…");
        assertThat(at(s, 0)).isEqualTo("térdem");
    }

    @Test
    void testAround_shouldReturnEveryOccurrenceInWindow() {
        var s = ChatSearchSnippet.around("Térdem, térdem, és még egyszer TÉRDEM.", "térdem");
        assertThat(s.highlights()).hasSize(3);
        assertThat(at(s, 2)).isEqualTo("TÉRDEM");
    }

    @Test
    void testAround_shouldStripMarkdown_andFallBackToLead_whenNoMatch() {
        var s = ChatSearchSnippet.around("**Fontos:** pihenj", "xyz");
        assertThat(s.text()).isEqualTo("Fontos: pihenj");
        assertThat(s.highlights()).isEmpty();
    }

    @Test
    void testLead_shouldCutLongMessageAtWord() {
        var s = ChatSearchSnippet.lead("szó ".repeat(80));
        assertThat(s.text()).endsWith("…");
        assertThat(s.text().length()).isLessThanOrEqualTo(ChatSearchSnippet.LEAD + 1);
    }
}
