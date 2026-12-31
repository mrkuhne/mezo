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
        "Laktózérzékeny vagyok",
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
    void theBasisLineKeepsPlainDaysAndDropsInternalNames() {
        assertThat(FactCardWording.basisOrNull(" Kedden és csütörtökön is éjfél után feküdtél le. "))
                .isEqualTo("Kedden és csütörtökön is éjfél után feküdtél le.");
        assertThat(FactCardWording.basisOrNull("A hét megerősített minta-eseménye: Alvás ↔ Energia")).isNull();
        assertThat(FactCardWording.basisOrNull("e".repeat(301))).isNull();
        assertThat(FactCardWording.basisOrNull(" ")).isNull();
        assertThat(FactCardWording.basisOrNull(null)).isNull();
    }
}
