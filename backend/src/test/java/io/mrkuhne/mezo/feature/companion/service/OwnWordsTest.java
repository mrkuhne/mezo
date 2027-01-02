package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.port.LearningPausePort;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.function.Supplier;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.dao.QueryTimeoutException;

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

    /** A day is read once: half of his diary must not be taken for all of it. */
    @Test
    void aKindThatCannotBeReadFailsTheWholeDay() {
        FactReader journal = reader(FactType.JOURNAL, () -> List.of(fact(FactType.JOURNAL, "Naplóbejegyzés", "Nehéz nap.")));
        FactReader checkIns = reader(FactType.CHECK_IN, () -> {
            throw new QueryTimeoutException("broken");
        });
        UUID user = UUID.randomUUID();

        assertThat(ownWords(journal).of(AiFeature.LIFE_EVENTS, user, DAY)).containsExactly("NAPLÓ: Nehéz nap.");
        assertThatThrownBy(() -> ownWords(journal, checkIns).of(AiFeature.LIFE_EVENTS, user, DAY))
            .isInstanceOf(SystemRuntimeErrorException.class).hasMessageContaining("LIFELOG_FACTS_UNREADABLE");
    }

    private static OwnWords ownWords(FactReader... readers) {
        LearningPausePort noPause = mock(LearningPausePort.class);
        return new OwnWords(new LifeContext(List.of(readers), List.of(), noPause));
    }

    private static FactReader reader(FactType type, Supplier<List<LifeFact>> facts) {
        return new FactReader() {
            @Override
            public FactType type() {
                return type;
            }

            @Override
            public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
                return facts.get();
            }
        };
    }

    private static LifeFact fact(FactType type, String headline, String note) {
        return LifeFact.of(type, UUID.randomUUID(), DAY).headline(headline).note(note).build();
    }
}
