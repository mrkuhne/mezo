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
            "Forget that.", "Please forget that.", "forget this!", "Forget what I said.",
            "Please forget what I just told you", "Don't remember this.", "Don’t remember that.", "do not save that",
            "Don't store it.", "Delete what I just said.", "Forget about that, please.", "Forget everything about this.",
            "No, forget that.", "Ok so forget that", "Can you forget that?",
            "Could you please not save this?", "I liked it. Please don't keep that.", "Sure, and forget what I said."
    })
    void testClassify_shouldForgetLatest_forAForgetRequest(String text) {
        assertThat(ForgetIntent.classify(text)).isEqualTo(Verdict.FORGET_LATEST);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            // review 2026-12-19 (mezo-r36n9.485.23, A3): polite and reordered forms
            "Ezt felejtsd el.", "Ezt inkább felejtsd el, légyszi", "Ezt felejtsd el, kérlek.",
            "Kérlek felejtsd el, amit az előbb írtam a válásról.", "Töröld, amit az előbb mondtam.",
            "Nem akarom, hogy megjegyezd ezt.", "Ha lehet, ezt ne jegyezd meg.", "Ha nem gond, ezt ne jegyezd meg.",
            "If you don't mind, forget that.", "If possible, don't save that.", "Scratch that.", "Delete that.",
            // A4 regression pins: the plain requests still forget
            "Ezt ne mentsd.", "Felejtsd el ezt.", "Felejtsd el.", "Kérlek, felejtsd el.", "Ne jegyezd meg, amit mondtam.",
            "Ezt ne jegyezd meg.",
            // final review: „ne mentsd / ne tárold” still forget with the pronoun, a whole-message "scratch that" too
            "Ezt inkább ne tárold.", "Ne tárold el.", "Ne mentsd el ezt.", "Ezt ne mentsd el, kérlek.",
            "Ok, scratch that.", "Please delete that."
    })
    void testClassify_shouldForgetLatest_forPoliteAndReorderedRequests(String text) {
        assertThat(ForgetIntent.classify(text)).isEqualTo(Verdict.FORGET_LATEST);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            // A4: ordinary sentences, packaging text, reported speech, the idiom "forget it"
            "A dobozon az áll, hogy ne tárold a napon a fehérjeport.", "A recept szerint ezt ne tárold hűtőben.",
            "Azt ne mentsd el a naplóba, csak mondd meg mennyi kalória.", "Ezt ne mentsd étkezésként, csak kérdezem.",
            "Felejtsd el ezt, mondta az edzőm.", "Tegnap azt mondtam Petinek, hogy felejtsd el ezt.",
            "Az orvos azt tanácsolta: ne jegyezd meg a számokat, csak a trendet.", "Forget it.",
            "Ok, forget it, let's talk about the plan.", "Forget about it.",
            // a real hypothetical still does not forget
            "Ha azt mondanám, hogy felejtsd el ezt, mit csinálnál?",
            // final review: "don't save it" about a meal / a workout is a logging answer, never a memory forget
            "A mai edzést ne mentsd el.", "A vacsorát ne mentsd.", "Ne mentsd el!", "Még ne mentsd el.",
            "Ezt most ne mentsd el.", "A mai reggelit ne mentsd el, elrontottam.", "Kérlek ne mentsd.",
            // final review: a self-correction inside a message is not a forget
            "I had 3 eggs. Scratch that, 4 eggs.", "Ettem 3 tojást, scratch that, 4-et.",
            "I logged the wrong meal, delete that."
    })
    void testClassify_shouldBeNone_forOrdinarySentencesAndReportedSpeech(String text) {
        assertThat(ForgetIntent.classify(text)).isEqualTo(Verdict.NONE);
    }

    @ParameterizedTest
    @ValueSource(strings = {"Ezt felejtsd el.", "Ne jegyezd meg ezt", "Ezt ne mentsd", "Forget that", "Don't save this",
            "Scratch that.", "Töröld, amit mondtam", "Do not remember that", "Felejtsd el a tervet", "Forget it"})
    void testSoundsLikeForgetRequest_shouldBeTrue(String text) {
        assertThat(ForgetIntent.soundsLikeForgetRequest(text)).isTrue();
    }

    @ParameterizedTest
    @ValueSource(strings = {"Ne felejtsd el, hogy holnap edzés.", "Don't forget to stretch.", "Mi legyen vacsora?", "", "Mentsd el ezt a receptet.",
            "dont forget that I train on Tuesdays"})
    void testSoundsLikeForgetRequest_shouldBeFalse(String text) {
        assertThat(ForgetIntent.soundsLikeForgetRequest(text)).isFalse();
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
