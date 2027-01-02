package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;

/** Full rounds of A + B and one light week (owner, 2026-12-31, mezo-r36n9.593). */
class RoundsTest {

    @Test
    void onlyFullRoundsAndALightWeekAreAllowed() {
        assertThat(List.of(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11).stream().filter(Rounds::allowed)).containsExactly(5, 7, 9);
    }

    @Test
    void bothWeeksOfARoundShareItsPhase() {
        assertThat(Rounds.curve(List.of(), 5, 0)).containsExactly("MEV", "MEV", "MRV", "MRV", "Deload");
        assertThat(Rounds.curve(List.of(), 7, 0)).containsExactly("MEV", "MEV", "MAV", "MAV", "MRV", "MRV", "Deload");
        assertThat(Rounds.curve(List.of(), 9, 0))
            .containsExactly("MEV", "MEV", "MAV", "MAV", "MAV", "MAV", "MRV", "MRV", "Deload");
    }

    @Test
    void aStartedRoundKeepsThePhaseItBeganWith() {
        List<String> seven = Rounds.curve(List.of(), 7, 0);
        // week 3 of 7 is under way: round 2 stays a building round, so the shortened block has no peak
        assertThat(Rounds.curve(seven, 5, 3)).containsExactly("MEV", "MEV", "MAV", "MAV", "Deload");
        // week 5 is under way: the peak round it began stays a peak, and the added round is one more
        assertThat(Rounds.curve(seven, 9, 5))
            .containsExactly("MEV", "MEV", "MAV", "MAV", "MRV", "MRV", "MRV", "MRV", "Deload");
        // only the first round is under way
        assertThat(Rounds.curve(seven, 9, 2))
            .containsExactly("MEV", "MEV", "MAV", "MAV", "MAV", "MAV", "MRV", "MRV", "Deload");
    }

    @Test
    void aLengthNeverCutsAStartedWeekAndTheLightWeekClosesIt() {
        List<String> seven = Rounds.curve(List.of(), 7, 0);
        assertThat(Rounds.canBe(5, seven, 4)).isTrue();
        assertThat(Rounds.canBe(5, seven, 5)).as("week 5 is a hard week here").isFalse();
        assertThat(Rounds.canBe(9, seven, 6)).isTrue();
        assertThat(Rounds.canBe(9, seven, 7)).as("the light week is under way").isFalse();
        assertThat(Rounds.canBe(7, seven, 7)).as("no change").isTrue();
        assertThat(Rounds.canBe(8, seven, 0)).isFalse();
    }

    @Test
    void theRoundOfAWeek() {
        assertThat(List.of(1, 2, 3, 4, 5, 6).stream().map(Rounds::of)).containsExactly(1, 1, 2, 2, 3, 3);
    }

    @Test
    void aBlockThatWaitsStartsEarlyOnlyOnAMonday() {
        LocalDate planned = LocalDate.of(2027, 1, 18);
        assertThat(AbTemplate.startedOn(planned, LocalDate.of(2027, 1, 4))).isEqualTo(LocalDate.of(2027, 1, 4));
        assertThat(AbTemplate.startedOn(planned, planned)).isEqualTo(planned);
        assertThat(AbTemplate.startedOn(planned, planned.plusDays(3))).as("late, it goes on from its own Monday").isEqualTo(planned);
        assertThatThrownBy(() -> AbTemplate.startedOn(planned, LocalDate.of(2027, 1, 6)))
            .hasMessageContaining("TRAIN_WEEK_VARIANT_MONDAY");
    }
}
