package io.mrkuhne.mezo.feature.atlas.living.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.living.config.LivingProperties;
import java.time.LocalTime;
import java.util.stream.Stream;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;

/** The pure clock and mapping rules of the living state: boundary minutes and the documented mood table. */
class AtlasLivingRulesTest {

    private static final LivingProperties.Boundaries B = new LivingProperties.Boundaries(
        LocalTime.of(4, 0), LocalTime.of(7, 0), LocalTime.of(11, 0), LocalTime.of(14, 0), LocalTime.of(18, 0),
        LocalTime.of(21, 0), LocalTime.of(23, 0), LocalTime.of(4, 0), LocalTime.of(10, 0), LocalTime.of(18, 0));

    static Stream<Arguments> timeOfDay() {
        return Stream.of(
            Arguments.of("00:00", "night"), Arguments.of("03:59", "night"), Arguments.of("04:00", "early_morning"),
            Arguments.of("06:59", "early_morning"), Arguments.of("07:00", "morning"), Arguments.of("10:59", "morning"),
            Arguments.of("11:00", "midday"), Arguments.of("13:59", "midday"), Arguments.of("14:00", "afternoon"),
            Arguments.of("17:59", "afternoon"), Arguments.of("18:00", "evening"), Arguments.of("20:59", "evening"),
            Arguments.of("21:00", "late_evening"), Arguments.of("22:59", "late_evening"), Arguments.of("23:00", "night"),
            Arguments.of("23:59", "night"));
    }

    @ParameterizedTest(name = "{0} is {1}")
    @MethodSource("timeOfDay")
    void testTimeOfDay_shouldSwitchExactlyOnTheBoundaryMinute(String time, String expected) {
        assertThat(LivingRules.timeOfDay(LocalTime.parse(time), B)).isEqualTo(expected);
    }

    static Stream<Arguments> dayPhase() {
        return Stream.of(
            Arguments.of("00:00", "wind_down"), Arguments.of("03:59", "wind_down"), Arguments.of("04:00", "rise"),
            Arguments.of("09:59", "rise"), Arguments.of("10:00", "day"), Arguments.of("17:59", "day"),
            Arguments.of("18:00", "wind_down"), Arguments.of("23:59", "wind_down"));
    }

    @ParameterizedTest(name = "{0} is {1}")
    @MethodSource("dayPhase")
    void testDayPhase_shouldFollowTheClientsThreePhaseRule(String time, String expected) {
        assertThat(LivingRules.dayPhase(LocalTime.parse(time), B)).isEqualTo(expected);
    }

    @ParameterizedTest(name = "{0} -> {1}")
    @MethodSource("moods")
    void testVisualMood_shouldFollowTheDocumentedTable(String scenario, String expected, boolean recoveryMode,
                                                      String attention, String activity, String timeOfDay,
                                                      String dayPhase, String recovery, String load, String energy) {
        assertThat(LivingRules.visualMood(recoveryMode, attention, activity, timeOfDay, dayPhase, recovery, load, energy))
            .isEqualTo(expected);
    }

    static Stream<Arguments> moods() {
        return Stream.of(
            Arguments.of("recovery mode wins", "restorative", true, "high", "recovery_mode", "morning", "rise", "strained", "unknown", "low"),
            Arguments.of("attention high", "alert", false, "high", "idle", "morning", "rise", "okay", "balanced", "steady"),
            Arguments.of("in workout", "focused", false, "none", "in_workout", "morning", "rise", "recovered", "balanced", "high"),
            Arguments.of("pre workout", "focused", false, "medium", "pre_workout", "morning", "rise", "okay", "balanced", "steady"),
            Arguments.of("post workout", "calm", false, "none", "post_workout", "midday", "day", "recovered", "balanced", "high"),
            Arguments.of("night", "restorative", false, "none", "idle", "night", "wind_down", "recovered", "light", "high"),
            Arguments.of("wind down", "restorative", false, "none", "idle", "evening", "wind_down", "recovered", "light", "high"),
            Arguments.of("energised", "energised", false, "none", "idle", "morning", "rise", "recovered", "balanced", "high"),
            Arguments.of("strained", "restorative", false, "none", "idle", "midday", "day", "strained", "balanced", "low"),
            Arguments.of("overreaching", "restorative", false, "none", "idle", "midday", "day", "okay", "overreaching", "steady"),
            Arguments.of("default", "calm", false, "none", "idle", "midday", "day", "okay", "balanced", "steady"));
    }

    @ParameterizedTest(name = "verdict {0} is {1}")
    @MethodSource("loads")
    void testLoadState_shouldMapTheCapacityVerdict(String verdict, String expected) {
        assertThat(LivingRules.loadState(verdict)).isEqualTo(expected);
    }

    static Stream<Arguments> loads() {
        return Stream.of(Arguments.of("laza", "light"), Arguments.of("rendben", "balanced"), Arguments.of("szoros", "heavy"),
            Arguments.of("túl sok", "overreaching"), Arguments.of(null, "unknown"), Arguments.of("valami más", "unknown"));
    }
}
