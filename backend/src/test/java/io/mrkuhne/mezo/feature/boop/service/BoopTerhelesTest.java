package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.common.wait.Waiting;
import io.mrkuhne.mezo.feature.boop.service.BoopDay.LoadItem;
import io.mrkuhne.mezo.feature.boop.service.BoopTerheles.Terheles;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

/** The Terhelés daily score (mezo-r36n9.288.2) on the owner's own scale (mezo-r36n9.288.20). */
class BoopTerhelesTest {

    private final BoopTerheles terheles = new BoopTerheles(1200, 300);

    @Test
    void noDataAtAllIsNullNeverZero() {
        Terheles t = terheles.compute(day(null, null, null, List.of()), 80);
        assertThat(t.score()).isNull();
        assertThat(t.state()).isEqualTo("nodata");
        assertThat(t.targetMin()).isEqualTo(45);
        assertThat(t.targetMax()).isEqualTo(75);
    }

    @Test
    void stepsOnlyDays() {
        assertThat(terheles.compute(day(3000, null, null, List.of()), 80).score()).isEqualTo(11);
        assertThat(terheles.compute(day(6000, null, null, List.of()), 80).score()).isEqualTo(21);
        // movement alone never reads above a quarter of a hard day
        assertThat(terheles.compute(day(10000, null, null, List.of()), 80).score()).isEqualTo(25);
        assertThat(terheles.compute(day(40000, null, null, List.of()), 80).score()).isEqualTo(25);
        assertThat(terheles.compute(day(0, null, null, List.of()), 80).score()).isZero(); // a real zero-step day
    }

    @Test
    void gymSessionWithSteps() {
        Terheles t = terheles.compute(day(4000, null, null, List.of(new LoadItem("gym", 60, 8.0))), 80);
        assertThat(t.score()).isEqualTo(65);
        assertThat(t.state()).isEqualTo("in");
    }

    @Test
    void hardDayExceedsHundredUncapped() {
        Terheles t = terheles.compute(day(10000, null, null, List.of(
            new LoadItem("gym", 60, 8.0), new LoadItem("sport", 120, 7.0))), 80);
        assertThat(t.score()).isEqualTo(110);
        assertThat(t.state()).isEqualTo("over");
    }

    @Test
    void missingEffortUsesTheKindsDefault() {
        // gym 7, sport 6, health 5 → 60·7 + 60·6 + 60·5 = 1080 units → 95 %
        Terheles t = terheles.compute(day(null, null, null, List.of(new LoadItem("gym", 60, null),
            new LoadItem("sport", 60, null), new LoadItem("health", 60, null))), 80);
        assertThat(t.score()).isEqualTo(95);
    }

    @Test
    void trainingWithoutWearableStillScores() {
        assertThat(terheles.compute(day(null, null, null, List.of(new LoadItem("sport", 120, 7.0))), 80).score())
            .isEqualTo(83);
    }

    @Test
    void activeEnergyIsTheFallbackWhenStepsAreMissing() {
        // 200 kcal × 0.6 = 120 units → 100·ln(1.4)/ln(5) = 21
        assertThat(terheles.compute(day(null, 200, null, List.of()), 80).score()).isEqualTo(21);
        // steps win when both are there
        assertThat(terheles.compute(day(3000, 900, null, List.of()), 80).score()).isEqualTo(11);
        // a workout's own kcal is not added on top of the workout
        List<LoadItem> match = List.of(new LoadItem("sport", 120, 7.0));
        assertThat(terheles.compute(day(null, 490, null, match), 80).score())
            .isEqualTo(terheles.compute(day(null, null, null, match), 80).score());
    }

    @ParameterizedTest
    @CsvSource({"100,60,90", "85,60,90", "84,45,75", "70,45,75", "69,30,55", "50,30,55", "49,15,35", "35,15,35",
        "34,0,20", "0,0,20"})
    void targetBandFromRegeneracio(int forma, int min, int max) {
        Terheles t = terheles.compute(day(5000, null, null, List.of()), forma);
        assertThat(t.targetMin()).isEqualTo(min);
        assertThat(t.targetMax()).isEqualTo(max);
    }

    @Test
    void unknownRegeneracioMeansLearningWithoutBand() {
        Terheles t = terheles.compute(day(5000, null, null, List.of()), null);
        assertThat(t.score()).isNotNull();
        assertThat(t.targetMin()).isNull();
        assertThat(t.targetMax()).isNull();
        assertThat(t.state()).isEqualTo("learning");
    }

    @Test
    void underTheBand() {
        assertThat(terheles.compute(day(3000, null, null, List.of()), 90).state()).isEqualTo("under");
    }

    @Test
    void kimeloModeCapsTheBand() {
        Terheles t = terheles.compute(day(3000, null, new BoopDay.Recovery("Betegség", 2), List.of()), 95);
        assertThat(t.targetMin()).isZero();
        assertThat(t.targetMax()).isEqualTo(20);
        assertThat(t.state()).isEqualTo("in");
    }

    // ---------------------------------------------------------------- personal scale and week

    @Test
    void fewTrainingDaysKeepTheCommonScaleAndNoWeek() {
        Terheles t = terheles.compute(withHistory(sport(120, 7.0), history(5, 8, 600)), 80);
        assertThat(t.personal()).isFalse();
        assertThat(t.week()).isNull();
        assertThat(t.score()).isEqualTo(83);
    }

    @Test
    void alikeTrainingDaysPutATypicalDayInsideTheNormalBand() {
        // every training day 600 units → 100 % = 1050; gym or sport, the same units read the same
        List<BoopDay.DayLoad> h = history(8, 8, 600);
        Terheles sport = terheles.compute(withHistory(sport(100, 6.0), h), 80);
        Terheles gym = terheles.compute(withHistory(new LoadItem("gym", 95, 10.0, 15, null), h), 80);
        assertThat(sport.personal()).isTrue();
        assertThat(sport.score()).isEqualTo(73);
        assertThat(sport.state()).isEqualTo("in");
        assertThat(gym.score()).isEqualTo(73);
    }

    @Test
    void theHardestDaysSetTheScaleWhenTheyStandOut() {
        // 10 training days: 8 × 300, 2 × 900 → the 90th percentile (900) beats 1.75 × 300
        List<BoopDay.DayLoad> h = new ArrayList<>(history(10, 10, 300));
        h.set(h.size() - 1, dayLoad(1, 900));
        h.set(h.size() - 2, dayLoad(2, 900));
        assertThat(terheles.compute(withHistory(sport(150, 6.0), h), 80).score()).isEqualTo(100);
    }

    @Test
    void thePersonalScaleStaysWithinHalfAndDoubleOfTheCommonOne() {
        assertThat(terheles.compute(withHistory(sport(100, 6.0), history(8, 8, 60)), 80).score()).isEqualTo(100);
        assertThat(terheles.compute(withHistory(sport(400, 6.0), history(8, 8, 3000)), 80).score()).isEqualTo(100);
    }

    @Test
    void movementStaysUnderAQuarterOnThePersonalScaleToo() {
        BoopDay b = day(60000, null, null, List.of());
        assertThat(terheles.compute(withHistory(b, history(8, 8, 60)), 80).score()).isEqualTo(25);
    }

    @Test
    void theWeekComparesTheLastSevenDaysWithTheUsualWeek() {
        assertThat(terheles.compute(withHistory(sport(100, 6.0), weeks(0)), 80).week().state()).isEqualTo("less");
        BoopTerheles.Week usual = terheles.compute(withHistory(sport(100, 6.0), weeks(1)), 80).week();
        assertThat(usual.state()).isEqualTo("usual");
        assertThat(usual.percent()).isEqualTo(80);
        BoopTerheles.Week more = terheles.compute(withHistory(sport(100, 6.0), weeks(4)), 80).week();
        assertThat(more.state()).isEqualTo("more");
        assertThat(more.percent()).isEqualTo(200);
    }

    @Test
    void aFreshStartHasNoWeekYet() {
        // ten training days, but nothing is known from the basis' first week
        Terheles t = terheles.compute(withHistory(sport(100, 6.0), history(10, 20, 600)), 80);
        assertThat(t.personal()).isTrue();
        assertThat(t.week()).isNull();
    }

    // The waiting counts of the weekly comparison (mezo-r36n9.526): training days among the 28 before the last week.

    @Test
    void theWeekWaitsWithItsTrainingDayCount_whenTheyAreFew() {
        // five of the last eight days trained: two of them fall into the four basis weeks
        Terheles t = terheles.compute(withHistory(sport(120, 7.0), history(5, 8, 600)), 80);

        assertThat(t.week()).isNull();
        assertThat(t.weekWait().state()).isEqualTo(Waiting.State.COLLECTING);
        assertThat(t.weekWait().counts()).containsExactly(
            Waiting.count(2, BoopTerheles.MIN_TRAINING_DAYS, Waiting.Unit.TRAINING_DAY));
    }

    @Test
    void theWeekHasNoWait_whenTheComparisonExists() {
        Terheles t = terheles.compute(withHistory(sport(100, 6.0), weeks(1)), 80);

        assertThat(t.week()).isNotNull();
        assertThat(t.weekWait()).isNull();
    }

    @Test
    void theWeekStillWaitsOneShort_whenEnoughTrainingDaysDoNotReachBackFarEnough() {
        // ten training days in the basis, but nothing is known from its first week: never "6 / 6" while waiting
        Terheles t = terheles.compute(withHistory(sport(100, 6.0), history(10, 20, 600)), 80);

        assertThat(t.week()).isNull();
        assertThat(t.weekWait().counts()).containsExactly(
            Waiting.count(BoopTerheles.MIN_TRAINING_DAYS - 1, BoopTerheles.MIN_TRAINING_DAYS, Waiting.Unit.TRAINING_DAY));
    }

    @Test
    void theWeekWaitsFromZero_whenThereIsNoHistoryAtAll() {
        Terheles t = terheles.compute(withHistory(sport(100, 6.0), List.of()), 80);

        assertThat(t.weekWait().counts()).containsExactly(
            Waiting.count(0, BoopTerheles.MIN_TRAINING_DAYS, Waiting.Unit.TRAINING_DAY));
    }

    @Test
    void aRecordedWalkIsMovementNotTraining() {
        LoadItem walk = new LoadItem("walk", 120, null, null, 500);
        assertThat(terheles.compute(day(3000, null, null, List.of(walk)), 80).score()).isEqualTo(11); // its steps count
        assertThat(terheles.compute(day(null, null, null, List.of(walk)), 80).score()).isEqualTo(25); // capped
        List<BoopDay.DayLoad> walks = IntStream.rangeClosed(1, 34).mapToObj(i -> new BoopDay.DayLoad(
            BoopBriefFixtures.DAY.minusDays(35 - i), List.of(walk), null, null)).toList();
        assertThat(terheles.compute(withHistory(walk, walks), 80).personal()).isFalse();
    }

    @Test
    void aSessionOfUnknownLengthIsNoZero() {
        LoadItem unknown = new LoadItem("sport", 0, 6.0);
        assertThat(terheles.compute(day(null, null, null, List.of(unknown)), 80).score()).isNull();
        assertThat(terheles.compute(day(null, 200, null, List.of(unknown)), 80).score()).isEqualTo(21);
    }

    @Test
    void yesterdayUnitsForRegeneracio() {
        assertThat(terheles.yesterdayUnits(withHistory(sport(100, 6.0), List.of(dayLoad(1, 600))))).isEqualTo(600);
        assertThat(terheles.yesterdayUnits(day(1000, null, null, List.of()))).isNull();
    }

    @Test
    void yesterdayPercentOnTheCommonAndOnThePersonalScale() {
        assertThat(terheles.yesterdayPercent(day(1000, null, null, List.of()))).isNull();
        BoopDay common = withHistory(sport(100, 6.0), List.of(dayLoad(1, 600)));
        assertThat(terheles.yesterdayPercent(common)).isEqualTo(68); // ln(3) / ln(5)
        // ten 600-unit days: the owner's own 100 % is 1.75 × 600 = 1050
        BoopDay personal = withHistory(sport(100, 6.0), weeks(6));
        assertThat(terheles.yesterdayPercent(personal)).isEqualTo(73); // ln(3) / ln(4.5)
        assertThat(terheles.yesterdayPercent(personal)).isEqualTo(terheles.compute(personal, 70).score());
    }

    private static LoadItem sport(int minutes, double rpe) {
        return new LoadItem("sport", minutes, rpe);
    }

    private static BoopDay.DayLoad dayLoad(int daysAgo, int units) {
        return new BoopDay.DayLoad(BoopBriefFixtures.DAY.minusDays(daysAgo),
            units == 0 ? List.of() : List.of(sport(units / 6, 6.0)), null, null);
    }

    /** {@code trained} of the last {@code within} days carry {@code units}; the rest of the history is empty. */
    private static List<BoopDay.DayLoad> history(int trained, int within, int units) {
        return IntStream.iterate(BoopDay.LOAD_HISTORY_DAYS, i -> i >= 1, i -> i - 1)
            .mapToObj(i -> dayLoad(i, i <= within && i > within - trained ? units : 0)).toList();
    }

    /** Ten 600-unit days in the four basis weeks (a usual week of 1500), {@code recent} in the last six days. */
    private static List<BoopDay.DayLoad> weeks(int recent) {
        return IntStream.iterate(BoopDay.LOAD_HISTORY_DAYS, i -> i >= 1, i -> i - 1)
            .mapToObj(i -> dayLoad(i, i <= 6 ? (i <= recent ? 600 : 0) : i >= 25 ? 600 : 0)).toList();
    }

    private static BoopDay withHistory(LoadItem today, List<BoopDay.DayLoad> history) {
        return withHistory(day(null, null, null, List.of(today)), history);
    }

    private static BoopDay withHistory(BoopDay d, List<BoopDay.DayLoad> history) {
        return new BoopDay(d.date(), d.sleep(), d.sleepTargetMin(), d.bedtimeTarget(), d.nightsKnown(),
            d.deepSleepWeek(), d.restingHrWeek(), d.baselineRestingHr(), d.baselineDeepMin(), d.restingHr(),
            d.hrToday(), d.steps(), d.activeKcal(), d.session(), d.yesterdayLoad(), d.meals(), d.kcalSoFar(),
            d.kcalTarget(), d.proteinG(), d.proteinTarget(), d.carbsG(), d.fatG(), d.checkins(), d.intention(),
            d.observations(), d.calendar(), d.weight(), d.recovery(), d.seasonRules(), d.sport(), d.todayLoad(),
            history);
    }

    static BoopDay day(Integer steps, Integer activeKcal, BoopDay.Recovery recovery, List<LoadItem> load) {
        return new BoopDay(BoopBriefFixtures.DAY, null, 480, LocalTime.of(22, 30), 40,
            Collections.nCopies(7, null), Collections.nCopies(7, null), null, null, null, null, steps, activeKcal,
            null, new BoopDay.WorkoutLoad(0, 0), List.of(), 0, 2400, 0, 160, 0, 0, List.of(),
            new BoopDay.Intention(null, List.of()), List.of(),
            new BoopDay.Calendar(0, Collections.nCopies(BoopDay.BUSY_SLOTS, false), List.of()), null, recovery, "",
            List.of(), load);
    }
}
