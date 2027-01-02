package io.mrkuhne.mezo.feature.lifelog.fact;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;

/** How the facts of a day become the one number the pattern seekers look at (mezo-r36n9.585, spec §6 G4). */
class DailySeriesTest {

    private static final LocalDate MON = LocalDate.of(2026, 6, 8);
    private static final LocalDate TUE = MON.plusDays(1);

    @Test
    void severalOfADayAddUpAverageOrPeak() {
        List<LifeFact> sessions = List.of(rpe(MON, 6), rpe(MON, 9), rpe(TUE, 4));

        assertThat(DailySeries.sum(Measure.RPE, FactType.SPORT).of(sessions)).isEqualTo(Map.of(MON, 15.0, TUE, 4.0));
        assertThat(DailySeries.mean(Measure.RPE, FactType.SPORT).of(sessions)).isEqualTo(Map.of(MON, 7.5, TUE, 4.0));
        assertThat(DailySeries.max(Measure.RPE, FactType.SPORT).of(sessions)).isEqualTo(Map.of(MON, 9.0, TUE, 4.0));
    }

    @Test
    void aFactWithoutTheNumberIsNoDayOfZero() {
        LifeFact without = LifeFact.of(FactType.SPORT, null, MON).headline("Mozgás").build();

        assertThat(DailySeries.sum(Measure.RPE, FactType.SPORT).of(List.of(without))).isEmpty();
        assertThat(DailySeries.sum(Measure.RPE, FactType.SPORT).of(List.of(without, rpe(MON, 5))))
            .isEqualTo(Map.of(MON, 5.0));
    }

    @Test
    void whatIsOnlyPlannedOrWasSkippedDidNotHappen() {
        LifeFact planned = LifeFact.of(FactType.SPORT, null, MON).headline("Röpi").status(FactStatus.PLANNED)
            .measure(Measure.DURATION_MIN, 90).build();
        LifeFact skipped = LifeFact.of(FactType.SPORT, null, TUE).headline("Röpi").status(FactStatus.SKIPPED)
            .measure(Measure.DURATION_MIN, 90).build();

        assertThat(DailySeries.sum(Measure.DURATION_MIN, FactType.SPORT).of(List.of(planned, skipped))).isEmpty();
        assertThat(DailySeries.count(FactType.SPORT).of(List.of(planned, skipped))).isEmpty();
    }

    @Test
    void aZeroReadingMayMeanTheWatchWasOff() {
        LifeFact off = LifeFact.of(FactType.DAILY_METRIC, null, MON).headline("0 lépés").measure(Measure.STEPS, 0).build();

        assertThat(DailySeries.max(Measure.STEPS, FactType.DAILY_METRIC).of(List.of(off))).isEqualTo(Map.of(MON, 0.0));
        assertThat(DailySeries.max(Measure.STEPS, FactType.DAILY_METRIC).aboveZero().of(List.of(off))).isEmpty();
    }

    @Test
    void factsOfOtherKindsAndTheLeftOutOnesDoNotCount() {
        LifeFact walk = LifeFact.of(FactType.SPORT, null, MON).headline("Séta").kind("walking").measure(Measure.RPE, 2)
            .build();
        LifeFact meal = LifeFact.of(FactType.MEAL, null, MON).headline("Ebéd").measure(Measure.RPE, 3).build();

        assertThat(DailySeries.sum(Measure.RPE, FactType.SPORT).except(f -> f.kind().equals("walking"))
            .of(List.of(walk, meal, rpe(MON, 7)))).isEqualTo(Map.of(MON, 7.0));
    }

    @Test
    void theFirstKnownOfTwoNumbersCounts() {
        LifeFact measured = LifeFact.of(FactType.SPORT, null, MON).headline("Mozgás").measure(Measure.KCAL, 300).build();
        LifeFact estimated = LifeFact.of(FactType.RUN, null, MON).headline("Futás").measure(Measure.KCAL_ESTIMATE, 200)
            .build();
        DailySeries burned = DailySeries.sum(Measure.KCAL, FactType.SPORT, FactType.RUN).orElse(Measure.KCAL_ESTIMATE);

        assertThat(burned.of(List.of(measured, estimated))).isEqualTo(Map.of(MON, 500.0));
        assertThat(burned.measures()).containsExactly(Measure.KCAL, Measure.KCAL_ESTIMATE);
    }

    @Test
    void theLatestHourOfTheDay() {
        LifeFact lunch = LifeFact.of(FactType.MEAL, null, MON).headline("Ebéd").at(LocalTime.of(12, 30)).build();
        LifeFact dinner = LifeFact.of(FactType.MEAL, null, MON).headline("Vacsora").at(LocalTime.of(20, 15, 40)).build();
        LifeFact untimed = LifeFact.of(FactType.MEAL, null, TUE).headline("Uzsonna").build();

        assertThat(DailySeries.latestHour(FactType.MEAL).of(List.of(dinner, lunch, untimed)))
            .isEqualTo(Map.of(MON, 20.25));
    }

    @Test
    void countTellsHowMany() {
        assertThat(DailySeries.count(FactType.SPORT).of(List.of(rpe(MON, 6), rpe(MON, 9), rpe(TUE, 4))))
            .isEqualTo(Map.of(MON, 2.0, TUE, 1.0));
    }

    private static LifeFact rpe(LocalDate day, int value) {
        return LifeFact.of(FactType.SPORT, null, day).headline("Mozgás").measure(Measure.RPE, value).build();
    }
}
