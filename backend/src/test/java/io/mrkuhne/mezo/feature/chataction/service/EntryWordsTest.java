package io.mrkuhne.mezo.feature.chataction.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.function.Function;
import org.junit.jupiter.api.Test;

class EntryWordsTest {

    private static final List<String> MINE = List.of("Omega-3", "D-vitamin", "C-vitamin", "Magnézium citrát",
        "Nyújtás, 5 perc", "Tej", "Tejföl", "Csirkemell", "Kávé");

    private static List<String> find(String words) {
        return EntryWords.find(words, MINE, Function.identity());
    }

    @Test
    void testFind_shouldIgnoreEndingsAccentsAndArticles_butNeverALetter() {
        assertThat(find("az omegát")).containsExactly("Omega-3");
        assertThat(find("d vitamint")).containsExactly("D-vitamin");
        assertThat(find("vitamin")).containsExactly("D-vitamin", "C-vitamin");
        assertThat(find("magnéziumot")).containsExactly("Magnézium citrát");
        assertThat(find("nyujtas")).containsExactly("Nyújtás, 5 perc");
        assertThat(find("csirkét")).containsExactly("Csirkemell");
        assertThat(find("tejet")).containsExactly("Tej");
        assertThat(find("tej")).containsExactly("Tej");
        assertThat(find("kávét")).containsExactly("Kávé");
        assertThat(find("cink")).isEmpty();
        assertThat(find(" ")).isEmpty();
    }
}
