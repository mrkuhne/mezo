package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.boop.service.BoopDay.Sleep;
import io.mrkuhne.mezo.feature.boop.service.BoopDay.WorkoutLoad;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import org.junit.jupiter.api.Test;

class BoopScoresTest {

    private final BoopScores scores = new BoopScores(9000);

    private static Sleep night(int min, Integer quality) {
        return new Sleep(null, "23:00", "07:00", min, null, null, null, null, quality, List.of());
    }

    private static BoopDay day(Sleep sleep, int nights, Double baseline, Integer rhr, Integer steps,
                               int kcalSoFar, int kcalTarget) {
        return new BoopDay(LocalDate.of(2026, 11, 10), sleep, 480, LocalTime.of(23, 0), nights,
                List.of(), List.of(), baseline, null, rhr, null, steps, null, null,
                new WorkoutLoad(0, 0), List.of(), kcalSoFar, kcalTarget, 0, 0, 0, 0,
                List.of(), null, List.of(), null, null, null);
    }

    @Test
    void noNightMeansNoSleepScore() {
        var s = scores.compute(day(null, 60, 59.0, 57, 1000, 0, 2000), LocalTime.of(9, 0));
        assertThat(s.alvas()).isNull();
        assertThat(s.forma()).isNull();
    }

    /** Regeneráció v2 (mezo-r36n9.288.21): the sum itself is tested in {@link BoopRegeneracioTest}. */
    @Test
    void formaAndPulseComeFromRegeneracio() {
        BoopDay d = day(night(384, 8), 1, 59.0, 58, 1000, 0, 2000)
            .withRegen(new BoopDay.RegenInputs(List.of(), java.util.Collections.nCopies(10, 59), null, null));
        var s = scores.compute(d, LocalTime.of(9, 0));
        // night 80 % → 70, pulse one beat under the usual → 79: (45·70 + 35·79) / 80 = 73.9
        assertThat(s.pulzus()).isEqualTo(79);
        assertThat(s.pulzusBpm()).isEqualTo(58);
        assertThat(s.forma()).isEqualTo(74).isEqualTo(s.regeneracio().score());
        assertThat(s.state()).isEqualTo("good");
    }

    @Test
    void fuelNullBeforeSeven() {
        var s = scores.compute(day(null, 0, null, null, null, 500, 2000), LocalTime.of(6, 59));
        assertThat(s.fuel()).isNull();
        var later = scores.compute(day(null, 0, null, null, null, 500, 2000), LocalTime.of(14, 0));
        assertThat(later.fuel()).isEqualTo(50);
    }

    @Test
    void stepsCapAt100() {
        var s = scores.compute(day(null, 0, null, null, 20000, 0, 2000), LocalTime.of(9, 0));
        assertThat(s.mozgas()).isEqualTo(100);
    }

    private static BoopDay dayWith(int targetMin, int load, Double baseline, Integer rhr) {
        BoopDay b = day(night(480, 10), 30, baseline, rhr, 0, 0, 2000);
        return new BoopDay(b.date(), b.sleep(), targetMin, b.bedtimeTarget(), 30, List.of(), List.of(),
                baseline, null, rhr, null, 0, null, null, new WorkoutLoad(load, 0), List.of(), 0, 2000,
                0, 0, 0, 0, List.of(), null, List.of(), null, null, null);
    }

    @Test
    void stateThresholds() {
        assertThat(BoopScores.stateOf(70)).isEqualTo("good");
        assertThat(BoopScores.stateOf(69)).isEqualTo("okay");
        assertThat(BoopScores.stateOf(50)).isEqualTo("okay");
        assertThat(BoopScores.stateOf(49)).isEqualTo("tired");
        assertThat(BoopScores.stateOf(null)).isEqualTo("learning");
    }

    @Test
    void fuelClampsAt100() {
        var s = scores.compute(day(null, 0, null, null, null, 3000, 2000), LocalTime.of(14, 0));
        assertThat(s.fuel()).isEqualTo(100);
    }

    @Test
    void fuelNullJustAfterSeven() {
        var s = scores.compute(day(null, 0, null, null, null, 300, 2000), LocalTime.of(7, 5));
        assertThat(s.fuel()).isNull();
    }

    @Test
    void noStepsMeansNoMovementScore() {
        // No wearable day: no score next to the "–" display, never a fake 0 level (review M5).
        assertThat(scores.compute(day(null, 0, null, null, null, 0, 2000), LocalTime.NOON).mozgas()).isNull();
    }

    @Test
    void partialStepsScoreProportionally() {
        assertThat(scores.compute(day(null, 0, null, null, 4500, 0, 2000), LocalTime.NOON).mozgas()).isEqualTo(50);
    }

    @Test
    void nonPositiveGoalsGiveNoScore() {
        var s = new BoopScores(0).compute(day(null, 0, null, null, 4500, 0, 2000), LocalTime.NOON);
        assertThat(s.mozgas()).isNull();
        assertThat(scores.compute(dayWith(0, 0, 59.0, 57), LocalTime.NOON).alvas()).isNull();
    }
}
