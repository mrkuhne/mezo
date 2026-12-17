package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.ForgetIntent.Verdict;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

/**
 * Atlas 1.3 (mezo-r36n9.485.3, switch {@code forget-v2}): English forget phrases, the quote / reported-speech guard and
 * the "forget everything" scope question. The v1 phrase set ({@link ForgetIntentTest}) must keep its verdicts, except
 * that a bare "felejtsd el mindent" now asks which scope instead of acting.
 */
class ForgetIntentV2Test {

    @ParameterizedTest
    @ValueSource(strings = {
            // the v1 Hungarian set still forgets the preceding message
            "Ezt ne jegyezd meg.", "Az Annásat inkább ne jegyezd meg.", "NE JEGYEZD MEG", "kérlek ne jegyezd meg ezt",
            "felejtsd el ezt", "Felejtsd el, amit mondtam.", "Felejtsd el az előzőt!", "Kérlek, felejtsd el!",
            "felejtsd el", "ezt ne mentsd", "Ezt inkább ne tárold.", "ne tárold el", "felejtsd el mindent erről",
            // English
            "Forget that.", "Please forget that.", "forget this!", "Forget it.", "Forget what I said.",
            "Please forget what I just told you", "Don't remember this.", "Don’t remember that.", "do not save that",
            "Don't store it.", "Delete what I just said.", "Forget about that, please.", "Forget everything about this.",
            "Forget about it.", "No, forget that.", "Ok so forget that", "Can you forget that?",
            "Could you please not save this?", "I liked it. Please don't keep that.", "Sure, and forget what I said."
    })
    void testClassify_shouldForgetLatest_forAForgetRequest(String text) {
        assertThat(ForgetIntent.classify(text)).isEqualTo(Verdict.FORGET_LATEST);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "Felejtsd el mindent!", "Kérlek, felejtsd el mindent.", "felejtsd el mindent, amit tudsz rólam",
            "Forget everything.", "Please forget everything you know about me.", "forget all of it",
            "Ok, forget everything."
    })
    void testClassify_shouldAskScope_forForgetEverything(String text) {
        assertThat(ForgetIntent.classify(text)).isEqualTo(Verdict.ASK_SCOPE);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            // v1 traps
            "Felejtsd el a tervet, csináljunk újat.", "Felejtsd el ezt a tervet", "Ne felejtsd el, hogy holnap edzés.",
            "Ne felejtsd el, amit mondtam.", "Jegyezd meg, hogy szeretem a kávét.", "Elfelejtettem bevenni a vitamint.",
            "Mentsd el ezt a receptet.", "Nem baj, ha nem jegyzed meg.", "", "   ",
            // quoted / reported / hypothetical (Review Focus 2)
            "A főnököm azt írta egy levélben: „ezt ne jegyezd meg”, jót nevettünk rajta.",
            "Azt mondta: felejtsd el ezt.", "Idézet: „ne jegyezd meg”", "Fordítsd le: ne jegyezd meg",
            "Ha azt mondanám, hogy felejtsd el ezt?", "Erre írtam neki, hogy \"felejtsd el\", de nem hallgatott rám.",
            "My boss wrote in an email: \"don't remember this\", we laughed about it.", "He said: 'forget that'",
            "She told me to forget it.", "Translate: forget that", "If I said forget that, would you?",
            "The song is called 'Forget it'.", "Quote: forget everything",
            // English traps
            "Don't forget that.", "Never forget this!", "I forgot that.", "I can't forget that", "Forget it, let's eat.",
            "Forget the plan, let's start over.", "Remember that I like coffee.", "Don't forget to stretch.",
            // review 2026-12-17: statements and questions about forgetting are not requests
            "I don't remember that at all", "I don't keep it in the fridge", "We don't store that at home",
            "I told you I'm vegan, did you forget that?", "Don't let me forget this!", "I'll just forget about it.",
            "Did you forget what I said?", "I don't remember what I said.", "You'll forget that anyway.",
            "Forget about it, let's eat.", "Don't forget everything on the list", "I forget everything lately",
            "Forget everything else, what should I train today?", "Ne felejtsd el mindent, amit tanultunk!"
    })
    void testClassify_shouldBeNone_forEverythingElse(String text) {
        assertThat(ForgetIntent.classify(text)).isEqualTo(Verdict.NONE);
    }

    @Test
    void testClassify_shouldBeNone_forNull() {
        assertThat(ForgetIntent.classify(null)).isEqualTo(Verdict.NONE);
    }
}
