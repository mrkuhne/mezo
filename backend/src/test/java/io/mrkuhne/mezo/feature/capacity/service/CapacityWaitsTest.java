package io.mrkuhne.mezo.feature.capacity.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.common.wait.Waiting;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;

/** What the capacity's results still wait for (mezo-r36n9.526); the targets are the learning properties'. */
class CapacityWaitsTest {

    private static final io.mrkuhne.mezo.feature.capacity.config.CapacityProperties P = ProposalGeneratorTest.props();
    private static final int DAYS = P.learning().minDays();
    private static final int LABELS = P.learning().minLabels();
    private static final LocalDate MONDAY = LocalDate.of(2026, 3, 16);

    private static CapacityDay day(LocalDate date, int fullDays, int labelledDays) {
        return new CapacityDay(date, "rendben", 0.8, LearningState.of(fullDays, labelledDays, P), fullDays, labelledDays,
            true, null, null, "");
    }

    @Test
    void learningWaitsWithBothCounts_whileEitherIsShort() {
        Waiting w = CapacityWaits.learning(DAYS - 5, 1, P);

        assertThat(w.state()).isEqualTo(Waiting.State.COLLECTING);
        assertThat(w.counts()).containsExactly(
            Waiting.count(DAYS - 5, DAYS, Waiting.Unit.DAY), Waiting.count(1, LABELS, Waiting.Unit.CLOSED_DAY));
        // the days are there, the closed days are not: still waiting, and the met count never passes its target
        assertThat(CapacityWaits.learning(DAYS + 9, LABELS - 1, P).counts()).containsExactly(
            Waiting.count(DAYS, DAYS, Waiting.Unit.DAY), Waiting.count(LABELS - 1, LABELS, Waiting.Unit.CLOSED_DAY));
    }

    @Test
    void learningHasNoWait_atAndAboveBothTargets() {
        assertThat(CapacityWaits.learning(DAYS, LABELS, P)).isNull();
        assertThat(CapacityWaits.learning(DAYS + 20, LABELS + 20, P)).isNull();
    }

    @Test
    void patternsHaveNoWait_whenOneIsShown() {
        assertThat(CapacityWaits.patterns(List.of(day(MONDAY, 2, 0)), true, P, MONDAY)).isNull();
    }

    @Test
    void patternsWaitWithTheLearningCounts_whileTheBaseIsStillLearned() {
        List<CapacityDay> week = List.of(day(MONDAY, 3, 1), day(MONDAY.plusDays(1), 4, 2), day(MONDAY.plusDays(2), 5, 2));

        // the state of the latest day up to today, not of a day that lies ahead
        assertThat(CapacityWaits.patterns(week, false, P, MONDAY.plusDays(1)).counts()).containsExactly(
            Waiting.count(4, DAYS, Waiting.Unit.DAY), Waiting.count(2, LABELS, Waiting.Unit.CLOSED_DAY));
        // a week that lies ahead: its first day
        assertThat(CapacityWaits.patterns(week, false, P, MONDAY.minusDays(3)).counts().getFirst())
            .isEqualTo(Waiting.count(3, DAYS, Waiting.Unit.DAY));
    }

    @Test
    void patternsSayNothingFound_onceTheBaseIsLearnedAndNoneIsShown() {
        Waiting w = CapacityWaits.patterns(List.of(day(MONDAY, DAYS, LABELS)), false, P, MONDAY);

        assertThat(w.state()).isEqualTo(Waiting.State.NO_FINDING);
        assertThat(w.counts()).isEmpty();
        assertThat(CapacityWaits.patterns(List.of(), false, P, MONDAY).state()).isEqualTo(Waiting.State.NO_FINDING);
    }

    /** Counts complete but the base is still the default one (no usable demand yet): not "nothing found". */
    @Test
    void patternsSayNothing_whileTheDayIsStillLearningForAnotherReason() {
        CapacityDay stillLearning = new CapacityDay(MONDAY, "rendben", 0.8, true, DAYS, LABELS, true, null, null, "");

        assertThat(CapacityWaits.patterns(List.of(stillLearning), false, P, MONDAY)).isNull();
    }
}
