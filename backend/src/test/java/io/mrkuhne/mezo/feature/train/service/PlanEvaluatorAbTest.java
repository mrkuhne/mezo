package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.train.config.VolumeProperties;
import io.mrkuhne.mezo.feature.train.service.PlanEvaluator.DaySets;
import io.mrkuhne.mezo.feature.train.service.PlanEvaluator.Fit;
import io.mrkuhne.mezo.feature.train.service.PlanEvaluator.Input;
import io.mrkuhne.mezo.feature.train.service.PlanEvaluator.MuscleResult;
import io.mrkuhne.mezo.feature.train.service.PlanEvaluator.PlanDay;
import io.mrkuhne.mezo.feature.train.service.PlanEvaluator.PlanExercise;
import io.mrkuhne.mezo.feature.train.service.PlanEvaluator.ProposalEdit;
import io.mrkuhne.mezo.feature.train.service.PlanEvaluator.Result;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.junit.jupiter.api.Test;

/** The evaluator on a plan of two alternating weeks: one week is asked about, the path is of both (mezo-r36n9.593). */
class PlanEvaluatorAbTest {

    private static final VolumeProperties PROPS;
    static {
        Map<String, VolumeProperties.Baseline> b = new LinkedHashMap<>();
        b.put("chest", new VolumeProperties.Baseline(8, 14, 20));
        b.put("back", new VolumeProperties.Baseline(10, 16, 22));
        PROPS = new VolumeProperties(new BigDecimal("0.5"), 2, b, new VolumeProperties.Bands(3, 2, 5, 8, 1, 2, 2, 4),
            new VolumeProperties.WeeklyReview("auto"), 2, 1, 1, new VolumeProperties.Signals(3, 2, 7),
            new VolumeProperties.Evaluator(new BigDecimal("2.4"), new BigDecimal("1.0"), 6, 40, new BigDecimal("1")),
            Map.of());
    }

    private final List<PlanDay> days = new ArrayList<>();

    private void day(String week, String label, String workout, Object... exercises) {
        List<PlanExercise> list = new ArrayList<>();
        for (int i = 0; i < exercises.length; i += 2) {
            list.add(new PlanExercise((String) exercises[i], (Integer) exercises[i + 1], 0, true));
        }
        days.add(new PlanDay(label, list, null, week, workout));
    }

    private Input input(String week, Map<String, String> priorities) {
        return new Input(5, Rounds.curve(List.of(), 5, 0), days, priorities, Set.of(), false, 60, Set.of(), PROPS, false, week);
    }

    private MuscleResult muscle(Result r, String name) {
        return r.muscles().stream().filter(m -> name.equals(m.muscle())).findFirst().orElseThrow();
    }

    @Test
    void eachWeekIsMeasuredOnItsOwnDays() {
        day("A", "Hét", "húzás", "back", 4);
        day("A", "Pén", "húzás", "back", 4);
        day("B", "Sze", "húzás", "back", 4);

        Result a = PlanEvaluator.evaluate(input("A", Map.of("back", "grow")));
        assertThat(muscle(a, "back").weeklySets()).isEqualTo(8);
        assertThat(muscle(a, "back").spread()).containsExactly(new DaySets(0, 4), new DaySets(1, 4));
        assertThat(a.days()).extracting(PlanEvaluator.DayResult::dayIndex).containsExactly(0, 1);

        Result b = PlanEvaluator.evaluate(input("B", Map.of("back", "grow")));
        assertThat(muscle(b, "back").weeklySets()).isEqualTo(4);
        assertThat(muscle(b, "back").fit()).isEqualTo(Fit.BELOW);
        assertThat(b.days()).extracting(PlanEvaluator.DayResult::dayIndex).containsExactly(2);
    }

    @Test
    void thePathRunsThroughBothWeeks() {
        day("A", "Hét", "húzás", "back", 3);
        day("A", "Pén", "húzás", "back", 3);
        day("B", "Sze", "húzás", "back", 3);
        day("B", "Hét", "tolás", "chest", 4);

        for (String week : List.of("A", "B")) {
            assertThat(PlanEvaluator.evaluate(input(week, Map.of())).path()).extracting(w -> w.sets().getOrDefault("back", 0),
                w -> w.sets().getOrDefault("chest", 0)).containsExactly(
                org.assertj.core.groups.Tuple.tuple(6, 0), org.assertj.core.groups.Tuple.tuple(3, 4),
                org.assertj.core.groups.Tuple.tuple(8, 0), org.assertj.core.groups.Tuple.tuple(5, 5),
                org.assertj.core.groups.Tuple.tuple(6, 0));
        }
    }

    /** One edit names the workout's first day of the week; whoever applies it writes every day of the workout. */
    @Test
    void anEditCountsAsOftenAsItsWorkoutComes() {
        day("A", "Hét", "húzás", "back", 4);
        day("A", "Pén", "húzás", "back", 4);
        day("B", "Sze", "húzás", "back", 4);

        MuscleResult back = muscle(PlanEvaluator.evaluate(input("A", Map.of("back", "grow"))), "back"); // 10–16
        assertThat(back.diff()).isEqualTo(2);
        assertThat(back.proposal()).containsExactly(new ProposalEdit(0, 0, 1));
        assertThat(back.proposalBlocked()).isFalse();
    }

    @Test
    void anEditNeverLiftsTheOtherWeekOverItsCeiling() {
        day("A", "Hét", "kicsi", "back", 3, "back", 3);
        day("B", "Hét", "kicsi", "back", 3, "back", 3);
        day("B", "Csü", "nagy", "back", 5, "back", 5);

        MuscleResult back = muscle(PlanEvaluator.evaluate(input("A", Map.of("back", "grow"))), "back");
        assertThat(back.fit()).isEqualTo(Fit.BELOW);
        assertThat(back.proposal()).isEmpty();
        assertThat(back.proposalBlocked()).isTrue();
    }

    @Test
    void tooManySetsComeOffOncePerWorkout() {
        day("A", "Hét", "húzás", "back", 5, "back", 4);
        day("A", "Csü", "húzás", "back", 5, "back", 4);
        day("B", "Sze", "húzás", "back", 5, "back", 4);

        MuscleResult back = muscle(PlanEvaluator.evaluate(input("A", Map.of("back", "grow"))), "back");
        assertThat(back.diff()).isEqualTo(-2);
        assertThat(back.proposal()).containsExactly(new ProposalEdit(0, 0, -1));
    }

    /** Sunday of one week and Monday of the other touch. */
    @Test
    void heavyDaysAreCheckedAcrossTheTwoWeeks() {
        day("A", "Vas", "x", "back", 4);
        day("B", "Hét", "y", "back", 4);
        day("B", "Vas", "z", "back", 4);

        assertThat(muscle(PlanEvaluator.evaluate(input("A", Map.of())), "back").consecutiveHeavy())
            .containsExactly(new PlanEvaluator.ConsecutiveHeavy(0, 1, 4, 4));
        assertThat(muscle(PlanEvaluator.evaluate(input("B", Map.of())), "back").consecutiveHeavy()).isEmpty();
    }

    @Test
    void theBudgetIsOfTheAskedWeek() {
        day("A", "Hét", "húzás", "back", 3);
        day("A", "Pén", "húzás", "back", 3);
        day("B", "Sze", "húzás", "back", 3);

        Input a = input("A", Map.of("back", "maintain"));
        Input b = input("B", Map.of("back", "maintain"));
        assertThat(TierBudget.of(a, PlanEvaluator.evaluate(a)).usedSets()).isEqualTo(6);
        assertThat(TierBudget.of(b, PlanEvaluator.evaluate(b)).usedSets()).isEqualTo(3);
        assertThat(TierBudget.of(a, PlanEvaluator.evaluate(a)).capacitySets())
            .isEqualTo(2 * TierBudget.of(b, PlanEvaluator.evaluate(b)).capacitySets());
    }
}
