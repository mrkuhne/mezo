package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.ValueSource;

/**
 * Atlas 2.3 (mezo-r36n9.485.7): „jegyezd meg” — the owner's explicit request to remember. Precision over recall, as
 * with {@link ForgetIntent}: a missed request costs one more tap on the proposal; a false one persists a fact (even a
 * health fact) without a yes.
 */
class RememberIntentTest {

    @ParameterizedTest
    @ValueSource(strings = {
        "Jegyezd meg: laktózérzékeny vagyok.",
        "jegyezd meg, hogy hétfőnként nem edzek",
        "Laktózérzékeny vagyok, jegyezd meg.",
        "Kérlek, jegyezd meg, hogy vegetáriánus vagyok.",
        "Ezt jegyezd meg: reggel hatkor kelek.",
        "Jegyezd fel, hogy a bal vállam érzékeny.",
        "Ne felejtsd el, hogy gluténmentesen eszem.",
        "Tartsd észben, hogy éjszakás műszakban dolgozom.",
        "Oké, jegyezd meg ezt: ötször futok egy héten.",
        "Remember that I'm allergic to peanuts.",
        "Please remember: I work night shifts.",
        "I train at 6am, remember that.",
        "Can you remember that I don't eat pork?",
        "Keep in mind that I'm vegetarian.",
        "Don't forget that I swim on Sundays.",
        "Note this: I'm left-handed.",
    })
    void testMatches_shouldRecogniseARememberRequest(String text) {
        assertThat(RememberIntent.matches(text)).as(text).isTrue();
    }

    @ParameterizedTest
    @ValueSource(strings = {
        // the opposite request (a forget) — ForgetIntent owns these
        "Ezt ne jegyezd meg.",
        "ne jegyezd meg, kérlek",
        "Don't remember that.",
        "Forget that, please.",
        // someone else's words, a translation, a hypothetical
        "Az edzőm azt mondta: jegyezd meg, hogy a térd a lábujj fölött marad.",
        "„Jegyezd meg ezt a szabályt” — írta a tanár.",
        "My coach said remember that the knee stays over the toe.",
        "Translate: remember that I love you.",
        "Ha azt mondanám, jegyezd meg, mit csinálnál?",
        // statements and questions about remembering
        "Nem emlékszem, mit ettem tegnap.",
        "Emlékszel, mit mondtam a térdemről?",
        "Do you remember what I said about my knee?",
        "I remember that trip to Rome.",
        "Remember when we talked about running?",
        // a question that only mentions remembering — never a request, whatever follows
        "Remember that I told you about my divorce?",
        "Hey, remember that I mentioned my knee?",
        "Remember that I told you about my knee",
        "Jegyezd meg, hogy válófélben vagyok?",
        "Szerinted jegyezd meg: fáj a vállam?",
        "Elfelejtettem jegyezni a reggelit.",
        "",
    })
    void testMatches_shouldNotMatchWhatIsNotARequestToRemember(String text) {
        assertThat(RememberIntent.matches(text)).as(text).isFalse();
    }

    // --- B1: the request covers only what it points at (the scope) ---

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        // phrase first: its own sentence
        "Jegyezd meg, hogy kedden edzek. Amúgy cukorbeteg vagyok. | Jegyezd meg, hogy kedden edzek.",
        "Remember that I train on Tuesdays. By the way I am diabetic. | Remember that I train on Tuesdays.",
        // a bare phrase points at the sentence before it (pronoun)
        "Kedden edzek. Ezt jegyezd meg. Amúgy cukorbeteg vagyok. | Kedden edzek.",
        "I train on Tuesdays. Remember that. I am also diabetic. | I train on Tuesdays.",
        // the middle one of three
        "Szeretem a kávét. Jegyezd meg, hogy hétfőn nem edzek. Cukorbeteg vagyok. | Jegyezd meg, hogy hétfőn nem edzek.",
        "I like coffee. Please remember that I swim on Sundays. I am diabetic. | Please remember that I swim on Sundays.",
        // one sentence: the whole message
        "Jegyezd meg: laktózérzékeny vagyok. | Jegyezd meg: laktózérzékeny vagyok.",
        "Laktózérzékeny vagyok, jegyezd meg | Laktózérzékeny vagyok, jegyezd meg",
        // final review: a dot inside a date, a number or an abbreviation does not end the sentence
        "Jegyezd meg, hogy 2027. március 3-án versenyem lesz. | Jegyezd meg, hogy 2027. március 3-án versenyem lesz.",
        "Jegyezd meg, hogy kb. 80 percet edzek. Amúgy fáradt vagyok. | Jegyezd meg, hogy kb. 80 percet edzek.",
        "Jegyezd meg: napi 2.5 liter vizet iszom. Ma esik. | Jegyezd meg: napi 2.5 liter vizet iszom.",
        // final review: a bare request FIRST points at the sentence after it — and only that one
        "Jegyezd meg! Vegán vagyok. Cukorbeteg vagyok. | Vegán vagyok.",
        "Kérlek jegyezd meg. Laktózérzékeny vagyok. | Laktózérzékeny vagyok.",
    })
    void testScope_shouldCoverOnlyTheSentenceTheRequestPointsAt(String text, String expected) {
        assertThat(RememberIntent.scope(text).strip()).isEqualTo(expected.strip());
    }

    @Test
    void testScope_shouldBeEmptyWithoutARequest() {
        assertThat(RememberIntent.scope("Kedden edzek. Cukorbeteg vagyok.")).isEmpty();
        assertThat(RememberIntent.scope(null)).isEmpty();
        assertThat(RememberIntent.scope("Ezt ne jegyezd meg.")).isEmpty();
    }
}
