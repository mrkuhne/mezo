package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.boop.service.BoopDay.LoadItem;
import io.mrkuhne.mezo.feature.boop.service.BoopTerheles.Terheles;
import java.time.LocalTime;
import java.util.Collections;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

/** The Terhelés daily score (mezo-r36n9.288.2) — the formula and band of spec §10. */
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
        assertThat(terheles.compute(day(10000, null, null, List.of()), 80).score()).isEqualTo(32);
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
        assertThat(t.score()).isEqualTo(112);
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
        // 300 kcal × 0.6 = 180 units → 100·ln(1.6)/ln(5) = 29
        assertThat(terheles.compute(day(null, 300, null, List.of()), 80).score()).isEqualTo(29);
        // steps win when both are there
        assertThat(terheles.compute(day(10000, 900, null, List.of()), 80).score()).isEqualTo(32);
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

    static BoopDay day(Integer steps, Integer activeKcal, BoopDay.Recovery recovery, List<LoadItem> load) {
        return new BoopDay(BoopBriefFixtures.DAY, null, 480, LocalTime.of(22, 30), 40,
            Collections.nCopies(7, null), Collections.nCopies(7, null), null, null, null, null, steps, activeKcal,
            null, new BoopDay.WorkoutLoad(0, 0), List.of(), 0, 2400, 0, 160, 0, 0, List.of(),
            new BoopDay.Intention(null, List.of()), List.of(),
            new BoopDay.Calendar(0, Collections.nCopies(BoopDay.BUSY_SLOTS, false), List.of()), null, recovery, "",
            List.of(), load);
    }
}
