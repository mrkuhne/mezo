package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;

import io.mrkuhne.mezo.feature.train.service.SessionLoad.Kind;
import org.junit.jupiter.api.Test;

/** One session's load units (mezo-r36n9.288.20). */
class SessionLoadTest {

    @Test
    void gymCountsItsWorkingSets_soLongRestsAddNothing() {
        assertThat(SessionLoad.units(Kind.GYM, 60, 9.0, 15, null)).isEqualTo(540);
        assertThat(SessionLoad.units(Kind.GYM, 110, 9.0, 15, 900)).isEqualTo(540);
    }

    @Test
    void gymWithoutASetFallsBackToItsMinutes() {
        assertThat(SessionLoad.units(Kind.GYM, 60, null, 0, null)).isEqualTo(420);
        assertThat(SessionLoad.units(Kind.GYM, 60, 8.0, null, null)).isEqualTo(480);
    }

    @Test
    void sportCountsItsMinutesAndEffort() {
        assertThat(SessionLoad.units(Kind.SPORT, 120, 7.0, null, 490)).isEqualTo(840);
        assertThat(SessionLoad.units(Kind.SPORT, 120, null, null, null)).isEqualTo(720);
    }

    @Test
    void healthWorkoutEffortComesFromItsKcalPerMinute() {
        assertThat(SessionLoad.units(Kind.HEALTH, 30, null, null, 120)).isEqualTo(120); // 4 a minute
        assertThat(SessionLoad.units(Kind.HEALTH, 30, null, null, 30)).isEqualTo(90); // floor 3
        assertThat(SessionLoad.units(Kind.HEALTH, 30, null, null, 600)).isEqualTo(270); // ceiling 9
        assertThat(SessionLoad.units(Kind.HEALTH, 30, null, null, null)).isEqualTo(150); // unknown 5
        assertThat(SessionLoad.units(Kind.HEALTH, 0, null, null, 100)).isZero();
    }

    @Test
    void healthStrengthHoldsRestAndIsNeverALightWalk() {
        assertThat(SessionLoad.units(Kind.HEALTH_STRENGTH, 100, null, null, 400)).isCloseTo(480, within(1e-6));
        assertThat(SessionLoad.units(Kind.HEALTH_STRENGTH, 100, null, null, 800)).isCloseTo(640, within(1e-6));
        assertThat(SessionLoad.units(Kind.HEALTH_STRENGTH, 100, null, null, null)).isCloseTo(480, within(1e-6));
    }
}
