package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.NullSource;
import org.junit.jupiter.params.provider.ValueSource;

/** mezo-r36n9.606: what may stand on a „Jól tudom?” card. */
class FactCardWordingTest {

    @ParameterizedTest
    @ValueSource(strings = {
        "Hosszú munkanap után később fekszem le.",
        "Laktózérzékeny vagyok.",
        "Product owner vagyok.",
        "Esténként naplózom a napomat.",
        "Az étkezéseimet reggel rögzítettem.",
        "Ha keveset alszom, fáradtabb vagyok.",
        "Télen a rossz idő miatt ritkábban futok.",
        "Az üzeneteimre este válaszolok, a barátom délben válaszol.",
        "Reggel 6.30-kor kelek.",
        "Hétvégén 8 órát alszom.",
        "Új munkahelyen kezdtem.",
        "A nővérem Annának hívják.",
        "Szeretek esténként naplót írni."})
    void aPlainStatementAboutHimIsAnswerable(String text) {
        assertThat(FactCardWording.answerable(text)).isTrue();
    }

    @ParameterizedTest
    @NullSource
    @ValueSource(strings = {
        "  ",
        "Tényleg később fekszel le munka után?",
        "Alvás ↔ edzés",
        "Alvás és edzés",
        "Hétvégén később kelsz.",
        "Későn alszol el.",
        "Kedden éjfél után feküdtél le.",
        "Vacsorára gyakran halat ettél.",
        "Neked a reggeli edzés esik jól.",
        "Ha keveset alszik az ember, akkor fáradtabb.",
        "Későn fekszem le. Reggel fáradt vagyok.",
        "Sleep is better on weekends.",
        "Késői vacsora → rosszabb alvás.",
        "A sleep_quality alacsonyabb hétfőn.",
        "Az alvás és az energia korrelál (r=0,62).",
        "Az Owner hétvégén tovább alszik.",
        "A felhasználó hétvégén tovább alszik.",
        "A héten három napon rögzítettél étkezést.",
        "A hét megerősített minta-eseménye az alvásról szól.",
        "Kevés adatpont van a hétvégékről.",
        "The user sleeps longer on weekends."})
    void machineWordingIsNot(String text) {
        assertThat(FactCardWording.answerable(text)).isFalse();
    }

    @Test
    void anEssayIsNotACard() {
        assertThat(FactCardWording.answerable("a".repeat(FactCardWording.MAX_CHARS) + ".")).isFalse();
    }

    @Test
    void hisWordsAreShownOnlyWhenTheyStandInTheMessage() {
        String message = "Szia! A tejtől mindig megfájdul a hasam, mit ehetek helyette?";
        assertThat(FactCardWording.hisWordsOrNull(" a tejtől mindig megfájdul a hasam ", message))
                .isEqualTo("Ezt írtad: „a tejtől mindig megfájdul a hasam”");
        assertThat(FactCardWording.hisWordsOrNull("A TEJTOL, mindig megfájdul", message)).isNotNull();
        assertThat(FactCardWording.hisWordsOrNull("a tej mindig fájdalmat okoz", message)).isNull();
        assertThat(FactCardWording.hisWordsOrNull("jtől mindig", message)).isNull();
        assertThat(FactCardWording.hisWordsOrNull("…", message)).isNull();
        assertThat(FactCardWording.hisWordsOrNull("tejtől", null)).isNull();
        assertThat(FactCardWording.hisWordsOrNull("a ".repeat(200), "a ".repeat(200))).isNull();
    }

    @Test
    void theBasisLineKeepsPlainDaysAndDropsInternalNames() {
        assertThat(FactCardWording.basisOrNull(" Kedden és csütörtökön is éjfél után feküdtél le. "))
                .isEqualTo("Kedden és csütörtökön is éjfél után feküdtél le.");
        assertThat(FactCardWording.basisOrNull("A hét megerősített minta-eseménye: Alvás ↔ Energia")).isNull();
        assertThat(FactCardWording.basisOrNull("e".repeat(301))).isNull();
        assertThat(FactCardWording.basisOrNull(" ")).isNull();
        assertThat(FactCardWording.basisOrNull(null)).isNull();
    }
}
