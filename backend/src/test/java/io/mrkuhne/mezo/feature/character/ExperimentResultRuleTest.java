package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.character.service.szakertok.ExperimentResultRule;
import io.mrkuhne.mezo.feature.character.service.szakertok.ExperimentResultRule.Pair;
import io.mrkuhne.mezo.feature.character.service.szakertok.ExperimentResultRule.Result;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The code-decided result of a council experiment (mezo-r36n9.362 S2). */
class ExperimentResultRuleTest {

    private static final BigDecimal EPS = new BigDecimal("0.5");

    private static List<Pair> days(int yes, String yesValue, int no, String noValue) {
        List<Pair> out = new ArrayList<>();
        for (int i = 0; i < yes; i++) {
            out.add(new Pair(true, yesValue == null ? null : new BigDecimal(yesValue)));
        }
        for (int i = 0; i < no; i++) {
            out.add(new Pair(false, noValue == null ? null : new BigDecimal(noValue)));
        }
        return out;
    }

    @Test
    void testEvaluate_shouldBeInsufficient_whenFewerThanFiveYesDays() {
        Result r = ExperimentResultRule.evaluate(days(4, "8", 9, "6"), "up", EPS);

        assertThat(r.verdict()).isEqualTo(ExperimentResultRule.INSUFFICIENT);
        assertThat(r.yesDays()).isEqualTo(4);
        assertThat(r.noDays()).isEqualTo(9);
    }

    @Test
    void testEvaluate_shouldBeBetter_whenUpExpectedAndYesHigher() {
        Result r = ExperimentResultRule.evaluate(days(5, "7.4", 5, "6.6"), "up", EPS);

        assertThat(r.verdict()).isEqualTo(ExperimentResultRule.BETTER);
        assertThat(r.yesMean()).isEqualByComparingTo("7.40");
        assertThat(r.noMean()).isEqualByComparingTo("6.60");
    }

    @Test
    void testEvaluate_shouldBeWorse_whenUpExpectedAndYesLower() {
        assertThat(ExperimentResultRule.evaluate(days(6, "5", 6, "7"), "up", EPS).verdict())
                .isEqualTo(ExperimentResultRule.WORSE);
        assertThat(ExperimentResultRule.evaluate(days(6, "5", 6, "7"), "down", EPS).verdict())
                .isEqualTo(ExperimentResultRule.BETTER);
    }

    @Test
    void testEvaluate_shouldIgnoreDaysWithoutValue() {
        List<Pair> all = new ArrayList<>(days(5, "8", 5, "6"));
        all.addAll(days(6, null, 6, null));   // answered but nothing measured the day after

        Result r = ExperimentResultRule.evaluate(all, "up", EPS);

        assertThat(r.yesDays()).isEqualTo(5);
        assertThat(r.noDays()).isEqualTo(5);
        assertThat(r.verdict()).isEqualTo(ExperimentResultRule.BETTER);
    }

    @Test
    void testEvaluate_shouldBeSame_insideEpsilon() {
        assertThat(ExperimentResultRule.evaluate(days(5, "7.2", 5, "7.0"), "up", EPS).verdict())
                .isEqualTo(ExperimentResultRule.SAME);
    }
}
