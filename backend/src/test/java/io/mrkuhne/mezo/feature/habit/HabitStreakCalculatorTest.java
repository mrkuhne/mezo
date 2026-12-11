package io.mrkuhne.mezo.feature.habit;

import static io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.Kind.COUNTED;
import static io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.Kind.MISSED;
import static io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.Kind.SKIPPED;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.DayOutcome;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.Kind;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.Result;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.WeekState;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The forgiving streak (spec 2026-12-11-boop-szokasok §4.2): one miss per rolling 7 days is forgiven. */
class HabitStreakCalculatorTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 11);

    /** Days ending yesterday, oldest first. */
    private static List<DayOutcome> days(Kind... kinds) {
        List<DayOutcome> out = new ArrayList<>();
        for (int i = 0; i < kinds.length; i++) {
            out.add(new DayOutcome(TODAY.minusDays(kinds.length - i), kinds[i]));
        }
        return out;
    }

    @Test
    void allCountedGivesLength() {
        Result r = HabitStreakCalculator.compute(days(COUNTED, COUNTED, COUNTED, COUNTED, COUNTED), TODAY);
        assertThat(r.streakDays()).isEqualTo(5);
        assertThat(r.bestStreakDays()).isEqualTo(5);
        assertThat(r.forgivenThisWeek()).isFalse();
        assertThat(r.lastCountedDate()).isEqualTo(TODAY.minusDays(1));
    }

    @Test
    void oneMissIn7Forgiven() {
        Result r = HabitStreakCalculator.compute(days(COUNTED, COUNTED, MISSED, COUNTED, COUNTED), TODAY);
        assertThat(r.streakDays()).isEqualTo(4); // the forgiven day holds the run but adds nothing
        assertThat(r.forgivenThisWeek()).isTrue();
        assertThat(r.states().get(TODAY.minusDays(3))).isEqualTo(WeekState.FORGIVEN);
    }

    @Test
    void secondMissIn7Ends() {
        Result r = HabitStreakCalculator.compute(days(COUNTED, MISSED, COUNTED, MISSED, COUNTED), TODAY);
        assertThat(r.streakDays()).isEqualTo(1);
        assertThat(r.states().get(TODAY.minusDays(2))).isEqualTo(WeekState.MISSED);
    }

    @Test
    void missesEightDaysApartBothForgiven() {
        Result r = HabitStreakCalculator.compute(
            days(COUNTED, MISSED, COUNTED, COUNTED, COUNTED, COUNTED, COUNTED, COUNTED, MISSED, COUNTED), TODAY);
        assertThat(r.streakDays()).isEqualTo(8);
    }

    @Test
    void skippedNeitherCountsNorBreaks() {
        Result r = HabitStreakCalculator.compute(days(COUNTED, SKIPPED, SKIPPED, COUNTED), TODAY);
        assertThat(r.streakDays()).isEqualTo(2);
        assertThat(r.states().get(TODAY.minusDays(3))).isEqualTo(WeekState.SKIPPED);
    }

    @Test
    void todayPendingDoesNotBreak() {
        List<DayOutcome> d = days(COUNTED, COUNTED);
        d.add(new DayOutcome(TODAY, MISSED)); // today is still open
        Result r = HabitStreakCalculator.compute(d, TODAY);
        assertThat(r.streakDays()).isEqualTo(2);
        assertThat(r.states().get(TODAY)).isEqualTo(WeekState.AHEAD);
    }

    @Test
    void todayCountedAddsADay() {
        List<DayOutcome> d = days(COUNTED, COUNTED);
        d.add(new DayOutcome(TODAY, COUNTED));
        assertThat(HabitStreakCalculator.compute(d, TODAY).streakDays()).isEqualTo(3);
    }

    @Test
    void bestKeptAfterBreak() {
        Kind[] k = new Kind[14];
        for (int i = 0; i < 10; i++) {
            k[i] = COUNTED;
        }
        k[10] = MISSED;
        k[11] = MISSED;
        k[12] = COUNTED;
        k[13] = COUNTED;
        Result r = HabitStreakCalculator.compute(days(k), TODAY);
        assertThat(r.streakDays()).isEqualTo(2);
        assertThat(r.bestStreakDays()).isEqualTo(10);
    }
}
