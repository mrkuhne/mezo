package io.mrkuhne.mezo.feature.companion.reflection.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.reflection.service.PatternObservationDays.Day;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.599: which day speaks for a pattern — pure, no database. */
class PatternObservationDaysTest {

    private static final LocalDate FROM = LocalDate.of(2026, 11, 1);
    private static final LocalDate TO = FROM.plusDays(29);

    /** Day i of the window gets values[i]; NaN = nothing recorded. */
    private static Map<LocalDate, Double> series(int shift, double... values) {
        var out = new HashMap<LocalDate, Double>();
        for (int i = 0; i < values.length; i++) {
            if (!Double.isNaN(values[i])) {
                out.put(FROM.plusDays(i + (long) shift), values[i]);
            }
        }
        return out;
    }

    private static PatternObservationDays of(Map<LocalDate, Double> a, Map<LocalDate, Double> b, int lag, boolean claimHigh) {
        return PatternObservationDays.of(a, b, lag, false, false, claimHigh, FROM, TO);
    }

    private static String marks(PatternObservationDays days) {
        var out = new StringBuilder();
        days.days().forEach(d -> out.append(d.supports() == null ? '.' : d.supports() ? '+' : '-'));
        return out.toString();
    }

    @Test
    void of_shouldCountBothTogetherAndNeitherAsSupport_whenTheClaimIsPositive() {
        // medians 5 and 7.5: neither, effect alone, both, cause alone
        assertThat(marks(of(series(0, 1, 2, 8, 9), series(0, 5, 9, 9.5, 6), 0, true))).isEqualTo("+-+-");
    }

    @Test
    void of_shouldNameTheLowSideOfTheEffect_whenTheClaimIsNegative() {
        PatternObservationDays days = of(series(0, 1, 2, 8, 9), series(0, 9, 8, 3, 4), 0, false);

        assertThat(days.days()).extracting(Day::effect).containsExactly(false, false, true, true);
        assertThat(marks(days)).isEqualTo("++++");
    }

    @Test
    void of_shouldReadTheEffectOnTheLaterDay_whenThePlanHasALag() {
        PatternObservationDays days = of(series(0, 1, 9, 1, 9), series(1, 1, 9, 1, 9), 1, true);

        assertThat(days.counted()).hasSize(4);
        assertThat(days.days().getFirst().date()).isEqualTo(FROM);
        assertThat(marks(days)).isEqualTo("++++");
    }

    @Test
    void of_shouldKeepOneSidedDaysButNotCountThem_whenTheOtherSideIsMissing() {
        PatternObservationDays days = of(series(0, 1, 9, Double.NaN, 9), series(0, 1, 9, 9, Double.NaN), 0, true);

        assertThat(marks(days)).isEqualTo("++..");
        assertThat(days.days().get(2).cause()).isNull();
        assertThat(days.days().get(2).effect()).isTrue();
    }

    @Test
    void of_shouldCompareNothing_whenASeriesNeverChanges() {
        PatternObservationDays days = of(series(0, 5, 5, 5, 5), series(0, 1, 9, 1, 9), 0, true);

        assertThat(days.causeSplit().constant()).isTrue();
        assertThat(days.counted()).isEmpty();
        assertThat(days.paired()).hasSize(4);
        assertThat(days.examples(2)).as("the recorded days still show, unmarked").hasSize(4)
                .allMatch(d -> d.supports() == null);
    }

    @Test
    void of_shouldStillHaveTwoSides_whenTheMedianSitsOnTheEdge() {
        // the median is the maximum: „more than usual" would be empty, so the usual value joins the named side
        PatternObservationDays days = of(series(0, 2, 7, 7, 7), series(0, 1, 9, 9, 9), 0, true);

        assertThat(days.causeSplit().inclusive()).isTrue();
        assertThat(marks(days)).isEqualTo("++++");
    }

    @Test
    void trend_shouldCompareTheTwoHalves_whenThereAreTwiceTheNeededDays() {
        PatternObservationDays days = of(series(0, 1, 9, 1, 9, 1, 9, 1, 9), series(0, 9, 1, 1, 9, 1, 9, 1, 9), 0, true);

        assertThat(days.trend(4)).containsExactly(0.5, 1.0);
        assertThat(days.trend(5)).isEmpty();
    }

    @Test
    void examples_shouldPickThreeForAndTwoAgainstNewestFirst_whenThereAreEnoughDays() {
        PatternObservationDays days = of(series(0, 1, 9, 1, 9, 1, 9, 1, 9, 1, 9), series(0, 9, 1, 9, 9, 1, 9, 1, 9, 1, 1), 0, true);

        assertThat(days.examples(8)).hasSize(5);
        assertThat(days.examples(8)).isSortedAccordingTo((x, y) -> y.date().compareTo(x.date()));
        assertThat(days.examples(8).stream().filter(Day::supports)).hasSize(3);
        assertThat(days.examples(20)).hasSize(5).isEqualTo(days.counted().reversed().subList(0, 5));
    }

    @Test
    void words_shouldNameBothSidesOfEveryFollowedSeries() {
        Arrays.stream(MetricKey.values()).forEach(key -> {
            PatternObservationWords words = PatternObservationWords.of(key.wireKey());
            assertThat(words.high()).as(key.wireKey()).isNotBlank().isNotEqualTo(words.low());
            assertThat(words.label()).as(key.wireKey()).isNotEqualTo("érték");
            assertThat(words.line(1, 1)).as(key.wireKey()).containsIgnoringCase("másnap").doesNotContain("null");
            assertThat(PatternObservationWords.absence(key.wireKey())).as(key.wireKey()).isNotBlank().doesNotContain("null");
        });
    }

    /** „Több lépés után" has to stay a sentence for every side: no phrase that ends in a case or in „után" itself. */
    @Test
    void words_shouldReadWellBeforeUtan() {
        var keys = new ArrayList<>(Arrays.stream(MetricKey.values()).map(MetricKey::wireKey).toList());
        keys.addAll(List.of("people:Anna", "topic:munka"));
        for (String key : keys) {
            PatternObservationWords words = PatternObservationWords.of(key);
            for (String side : List.of(words.high(), words.low())) {
                assertThat(side).as(key).doesNotEndWith("után").doesNotEndWith("nélkül").doesNotEndWith("óta")
                        .doesNotEndWith("képest").doesNotEndWith("szövegeidben").doesNotContain("megszokottnál");
            }
        }
    }

    @Test
    void words_shouldSayWhatAMissingDayMeans() {
        assertThat(PatternObservationWords.absence("gym-volume-kg")).isEqualTo("nem volt kondiedzés");
        assertThat(PatternObservationWords.absence("people:Anna")).isEqualTo("nincs tőled elég szöveg");
        assertThat(PatternObservationWords.absence("checkin-stress")).isEqualTo("nincs adat erről: stressz");
    }

    @Test
    void words_shouldWriteValuesAsHeReadsThem() {
        assertThat(PatternObservationWords.of("sleep-duration-h").line(7.8333, 1)).isEqualTo("Alvás másnap: 7\u00a0óra 50\u00a0perc");
        assertThat(PatternObservationWords.of("steps").line(12400, 0)).isEqualTo("Lépések: 12\u00a0400\u00a0lépés");
        assertThat(PatternObservationWords.of("bedtime-hour").line(25.5, 0)).isEqualTo("Lefekvés: 1:30");
        assertThat(PatternObservationWords.of("checkin-mood").line(6.5, 0)).isEqualTo("Hangulat: 6,5/10");
        assertThat(PatternObservationWords.of("weight-delta-kg").line(-0.35, 0)).isEqualTo("Reggeli súlyváltozás: -0,35\u00a0kg");
        assertThat(PatternObservationWords.of("people:Anna").line(0, 0)).isEqualTo("„Anna” említése nélküli nap");
        assertThat(PatternObservationWords.of("people:Anna").line(1, 1)).isEqualTo("Másnap: „Anna” említése");
        assertThat(PatternObservationWords.of("weekend").line(1, 2)).isEqualTo("2 nappal később: hétvége");
        assertThat(PatternObservationWords.dayLabel("„Anna” említése", 1)).isEqualTo("„Anna” említése után");
    }
}
