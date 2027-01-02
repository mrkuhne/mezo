package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.train.service.AlternatingRaises.Raises;
import io.mrkuhne.mezo.feature.train.service.AlternatingRaises.Row;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Who takes the week's new sets in a block that alternates two weeks (spec 2026-12-30 §3, mezo-r36n9.593). */
class AlternatingRaisesTest {

    private static Row row(String name, int day, int sets, int times, int otherTimes) {
        return new Row(id(name), day, sets, 0, times, otherTimes);
    }

    private static UUID id(String name) {
        return UUID.nameUUIDFromBytes(name.getBytes(StandardCharsets.UTF_8));
    }

    private static Raises pick(int step, int top, Row... rows) {
        return AlternatingRaises.pick(List.of(rows), step, top, 5, 8);
    }

    @Test
    void theWorkoutOfBothWeeksGrowsFirst() {
        Raises r = pick(1, 20, row("only here", 0, 1, 1, 0), row("both weeks", 1, 3, 1, 1));
        assertThat(r.ids()).containsExactly(id("both weeks"));
    }

    @Test
    void theOneWeekWorkoutGetsWhatIsLeftOfTheStep() {
        Raises r = pick(2, 20, row("only here", 0, 1, 1, 0), row("both weeks", 1, 3, 1, 1));
        assertThat(r.ids()).containsExactly(id("both weeks"), id("only here"));
    }

    @Test
    void oneExerciseGrowsOnceAWeek() {
        assertThat(pick(2, 20, row("a", 0, 2, 1, 1)).ids()).containsExactly(id("a"));
    }

    @Test
    void aWorkoutTwiceInTheWeekUsesTwoOfTheStep() {
        Raises r = pick(2, 20, row("twice", 0, 2, 2, 1), row("once", 1, 3, 1, 1));
        assertThat(r.ids()).containsExactly(id("twice"));
    }

    @Test
    void aWorkoutTwiceInTheWeekStillGrowsWhenTheStepIsOne() {
        assertThat(pick(1, 20, row("twice", 0, 3, 2, 1)).ids()).containsExactly(id("twice"));
    }

    @Test
    void theHeavierWeekKeepsTheCeiling() {
        // this week 3 + 3 = 6, the other one 3 + 4 = 7 of 7: only what the other week does not hold may grow
        Row both = row("both weeks", 0, 3, 1, 1);
        Row here = row("only here", 1, 3, 1, 0);
        Row there = row("only there", 2, 4, 0, 1);
        assertThat(pick(2, 7, both, here, there).ids()).containsExactly(id("only here"));

        Raises none = pick(2, 7, both, there);
        assertThat(none.ids()).isEmpty();
        assertThat(none.atCeiling()).isTrue();
    }

    @Test
    void aTwiceAWeekWorkoutNeverPassesTheCeilingToGrow() {
        Raises r = pick(1, 7, row("twice", 0, 3, 2, 1));
        assertThat(r.ids()).isEmpty();
        assertThat(r.atCeiling()).isTrue();
    }

    @Test
    void aFullExerciseIsNoCeiling() {
        Raises r = pick(1, 20, row("full", 0, 5, 1, 1));
        assertThat(r.ids()).isEmpty();
        assertThat(r.atCeiling()).isFalse();
    }

    @Test
    void theDayTotalCountsEveryExerciseOfTheWorkout() {
        // the first day already holds 8 of the group: the raise goes to the other workout
        Raises r = pick(1, 20, row("a1", 0, 3, 1, 1), row("a2", 0, 5, 1, 1), row("b", 1, 4, 1, 1));
        assertThat(r.ids()).containsExactly(id("b"));
    }
}
