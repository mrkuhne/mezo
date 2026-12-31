package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Which weekly plan a date uses in a block that alternates two of them (mezo-r36n9.593). Values invented. */
class WeekVariantTest {

    private static final LocalDate MONDAY = LocalDate.of(2027, 1, 4);

    @Test
    void oddWeeksAreAAndEvenWeeksAreB() {
        assertThat(WeekVariant.of(MONDAY, MONDAY, 7)).isEqualTo("A");
        assertThat(WeekVariant.of(MONDAY, MONDAY.plusDays(6), 7)).isEqualTo("A");
        assertThat(WeekVariant.of(MONDAY, MONDAY.plusDays(7), 7)).isEqualTo("B");
        assertThat(WeekVariant.of(MONDAY, MONDAY.plusWeeks(2), 7)).isEqualTo("A");
    }

    @Test
    void theLightWeekUsesTheDaysOfA() {
        assertThat(WeekVariant.of(MONDAY, MONDAY.plusWeeks(6), 7)).isEqualTo("A");
        assertThat(WeekVariant.of(MONDAY, MONDAY.plusWeeks(9), 7)).as("past the end").isEqualTo("A");
    }

    @Test
    void beforeTheStartItIsAlreadyA() {
        assertThat(WeekVariant.of(MONDAY, MONDAY.minusDays(3), 7)).isEqualTo("A");
        assertThat(WeekVariant.of(MONDAY, MONDAY.minusWeeks(3), 7)).isEqualTo("A");
    }

    @Test
    void aWholeWeekShiftMovesTheLetterWithTheBlock() {
        LocalDate day = MONDAY.plusWeeks(3);
        assertThat(WeekVariant.of(MONDAY, day, 7)).isEqualTo("B");
        assertThat(WeekVariant.of(MONDAY.plusWeeks(1), day, 7)).isEqualTo("A");
    }

    @Test
    void aWeekSeesItsOwnRowsAndTheOnesWithoutALetter() {
        WorkoutSessionEntity a = row("A");
        WorkoutSessionEntity b = row("B");
        WorkoutSessionEntity both = row(null);

        assertThat(WeekVariant.rowsFor(List.of(a, b, both), "A")).containsExactly(a, both);
        assertThat(WeekVariant.rowsFor(List.of(a, b, both), "B")).containsExactly(b, both);
    }

    @Test
    void aBlockAlternatesOnlyWhenARowCarriesALetter() {
        assertThat(WeekVariant.alternates(List.of(row(null), row(null)))).isFalse();
        assertThat(WeekVariant.alternates(List.of(row(null), row("B")))).isTrue();
    }

    private static WorkoutSessionEntity row(String variant) {
        WorkoutSessionEntity s = new WorkoutSessionEntity();
        s.setId(UUID.randomUUID());
        s.setWeekVariant(variant);
        return s;
    }
}
