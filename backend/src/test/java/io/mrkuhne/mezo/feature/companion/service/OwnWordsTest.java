package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;

/** What counts as his own words on a day, whatever kind of fact carries them (mezo-r36n9.585). */
class OwnWordsTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 10);

    @ParameterizedTest
    @EnumSource(FactType.class)
    void everyKindOfFactBringsTheWordsHeWroteToIt(FactType type) {
        assertThat(OwnWords.lines(List.of(fact(type, "Valami történt", "Tamással voltam"))))
            .singleElement().asString().contains("Tamással voltam");
    }

    @Test
    void aFactWithoutHisWordsSaysNothing() {
        assertThat(OwnWords.lines(List.of(fact(FactType.WATER, "Víz: 0,7 l", "")))).isEmpty();
    }

    @Test
    void theLabelSaysWhereHeWroteIt() {
        assertThat(OwnWords.lines(List.of(
            fact(FactType.JOURNAL, "Naplóbejegyzés", "Nehéz nap."),
            fact(FactType.RITUAL, "Esti rituálé megvolt", "Jó volt."),
            fact(FactType.GRATITUDE, "Hála", "A reggeli csend."))))
            .containsExactly("NAPLÓ: Nehéz nap.", "ESTI REFLEXIÓ: Jó volt.", "HÁLA: A reggeli csend.");
    }

    /** These two are a sentence of his in themselves: the headline is what he wrote. */
    @Test
    void aDecisionAndAnIntentionAreHisWordsWithoutANote() {
        assertThat(OwnWords.lines(List.of(
            fact(FactType.DECISION, "Döntés: Korábban fekszem", ""),
            fact(FactType.DECISION, "Döntés kimenete: Korábban fekszem, 4/5", "Petra segített."),
            fact(FactType.INTENTION, "Napi szándék: Türelem", ""))))
            .containsExactly("Döntés: Korábban fekszem",
                "Döntés kimenete: Korábban fekszem, 4/5; Petra segített.", "Napi szándék: Türelem");
    }

    private static LifeFact fact(FactType type, String headline, String note) {
        return LifeFact.of(type, UUID.randomUUID(), DAY).headline(headline).note(note).build();
    }
}
