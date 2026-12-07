package io.mrkuhne.mezo.feature.train.service.sport;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;

import io.mrkuhne.mezo.feature.train.service.sport.SportMath.GymSession;
import io.mrkuhne.mezo.feature.train.service.sport.SportMath.GymSet;
import io.mrkuhne.mezo.feature.train.service.sport.SportMath.Recovery;
import io.mrkuhne.mezo.feature.train.service.sport.SportMath.SportSession;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import org.junit.jupiter.api.Test;

/** Muscle fatigue right now (S4 Edzés, mezo-r36n9.288.6): decay, reference, cap and the gym/sport split. */
class SportRecoveryTest {

    private static final LocalDate DAY = LocalDate.of(2026, 12, 7);
    private static final LocalDateTime NOON = DAY.atTime(12, 0);

    // 60 min, 2 quad sets + 2 biceps-long sets at RIR 2 → RPE 8 → load 480, 120 per set
    private static final GymSession GYM = new GymSession(DAY, 60, List.of(
        new GymSet("quad", 2), new GymSet("quad", 2), new GymSet("biceps-long", 2), new GymSet("biceps-long", 2)));

    private static Recovery row(List<Recovery> rows, String muscle) {
        return rows.stream().filter(r -> r.muscle().equals(muscle)).findFirst().orElseThrow();
    }

    @Test
    void freshSessionDividesByTheMusclesReference() {
        List<Recovery> r = SportMath.recovery(List.of(GYM), List.of(), NOON);
        // quad (large, 250): 240 / 250 = 0.96; biceps-long (small, 150): 240 / 150 = 1.6 → capped 1.0
        assertThat(row(r, "quad").fatigue()).isEqualTo(0.96);
        assertThat(row(r, "biceps-long").fatigue()).isEqualTo(1.0);
        assertThat(row(r, "biceps-long").gymPart()).isEqualTo(1.0);
        assertThat(r.get(0).muscle()).isEqualTo("biceps-long"); // most tired first
    }

    @Test
    void gymHalvesEveryFortyEightHoursAndSportEveryThirtySix() {
        assertThat(row(SportMath.recovery(List.of(GYM), List.of(), NOON.plusHours(48)), "quad").fatigue())
            .isEqualTo(0.48);
        SportSession vb = new SportSession(DAY, "volleyball", new BigDecimal("7"), null, 100, null); // load 700
        assertThat(row(SportMath.recovery(List.of(), List.of(vb), NOON), "shoulder-side").fatigue()).isEqualTo(1.0);
        assertThat(row(SportMath.recovery(List.of(), List.of(vb), NOON.plusHours(36)), "shoulder-side").fatigue())
            .isEqualTo(0.5);
        assertThat(SportMath.decay(DAY, DAY.atTime(7, 0), 48)).isEqualTo(1.0); // before noon of the same day
        assertThat(SportMath.decay(DAY.plusDays(1), NOON, 48)).isZero();       // a day after now is ignored
    }

    @Test
    void cappedPartsShrinkInProportionAndAddUp() {
        SportSession vb = new SportSession(DAY, "volleyball", new BigDecimal("7"), null, 100, null);
        // quad: gym 0.96 + sport 0.9 × 700 / 700 = 0.9 → 1.86 → capped; parts 0.52 / 0.48
        Recovery q = row(SportMath.recovery(List.of(GYM), List.of(vb), NOON), "quad");
        assertThat(q.fatigue()).isEqualTo(1.0);
        assertThat(q.gymPart()).isEqualTo(0.52);
        assertThat(q.sportPart()).isEqualTo(0.48);
        assertThat(q.gymPart() + q.sportPart()).isCloseTo(1.0, within(0.011));
    }

    @Test
    void unknownLoadAndFadedMusclesAreLeftOut() {
        GymSession noRir = new GymSession(DAY, 60, List.of(new GymSet("chest-mid", null)));
        SportSession noEffort = new SportSession(DAY, "volleyball", null, null, 90, null);
        assertThat(SportMath.recovery(List.of(noRir), List.of(noEffort), NOON)).isEmpty();
        // three weeks later quad is 0.96 × 0.5^10.5 ≈ 0.0007 → under 0.005, left out
        assertThat(SportMath.recovery(List.of(GYM), List.of(), NOON.plusDays(21))).isEmpty();
    }
}
