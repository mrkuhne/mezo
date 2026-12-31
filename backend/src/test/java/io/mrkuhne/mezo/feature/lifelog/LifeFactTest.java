package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.fact.Privacy;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** The shared form of a logged fact (mezo-r36n9.585, spec §5.1). */
class LifeFactTest {

    private static final LocalDate DAY = LocalDate.of(2026, 12, 30);

    @Test
    void aFactKeepsOnlyWhatIsKnown() {
        LifeFact fact = LifeFact.of(FactType.SPORT, UUID.randomUUID(), DAY).headline("séta, 30 perc")
            .detail("  ").note(null).measure(Measure.DURATION_MIN, 30).measure(Measure.RPE, null)
            .measure(Measure.KCAL, new BigDecimal("120.50")).build();

        assertThat(fact.status()).isEqualTo(FactStatus.DONE);
        assertThat(fact.detail()).isEmpty();
        assertThat(fact.note()).isEmpty();
        assertThat(fact.measures()).containsOnlyKeys(Measure.DURATION_MIN, Measure.KCAL)
            .containsEntry(Measure.KCAL, 120.5);
    }

    @Test
    void aFactWithoutTypeDayOrHeadlineIsRefused() {
        assertThatThrownBy(() -> LifeFact.of(FactType.SPORT, UUID.randomUUID(), DAY).build())
            .isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> LifeFact.of(null, UUID.randomUUID(), DAY).headline("x").build())
            .isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> LifeFact.of(FactType.SPORT, UUID.randomUUID(), null).headline("x").build())
            .isInstanceOf(SystemRuntimeErrorException.class);
    }

    /** Every table belongs to one type: two types cannot both own a change of the same row. */
    @Test
    void everyTableHasOneOwnerAmongTheTypes() {
        Set<String> seen = new HashSet<>();
        Arrays.stream(FactType.values()).flatMap(t -> t.tables().stream())
            .forEach(table -> assertThat(seen.add(table)).as(table).isTrue());
        Arrays.stream(StandingType.values()).flatMap(t -> t.tables().stream())
            .forEach(table -> assertThat(seen.add(table)).as(table).isTrue());
        assertThat(FactType.values()).allSatisfy(t -> {
            assertThat(t.label()).isNotBlank();
            assertThat(t.tables()).isNotEmpty();
        });
    }

    /** What the owner writes about himself is intimate also where the numbers beside it are not. */
    @Test
    void theOwnersOwnWordsAreIntimate() {
        assertThat(FactType.JOURNAL.privacy()).isEqualTo(Privacy.INTIMATE);
        assertThat(FactType.GRATITUDE.privacy()).isEqualTo(Privacy.INTIMATE);
        assertThat(FactType.NEEDS.privacy()).isEqualTo(Privacy.INTIMATE);
        assertThat(FactType.DECISION.privacy()).as("its headline is his own sentence").isEqualTo(Privacy.INTIMATE);
        assertThat(FactType.CHECK_IN.privacy()).isEqualTo(Privacy.NORMAL);
        assertThat(FactType.CHECK_IN.notePrivacy()).isEqualTo(Privacy.INTIMATE);
        assertThat(FactType.JOURNAL.notePrivacy()).isEqualTo(Privacy.INTIMATE);
    }

    /** A value the app works out itself may change without anything being logged. */
    @Test
    void workedOutMeasuresAreMarked() {
        assertThat(Measure.MEAL_SCORE.derived()).isTrue();
        assertThat(Measure.KCAL_ESTIMATE.derived()).isTrue();
        assertThat(Measure.KCAL.derived()).isFalse();
        assertThat(Measure.WEIGHT_KG.derived()).isFalse();
    }
}
