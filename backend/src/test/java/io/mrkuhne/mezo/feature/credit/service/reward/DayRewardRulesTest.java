package io.mrkuhne.mezo.feature.credit.service.reward;

import static io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part.DONE;
import static io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part.NONE;
import static io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part.OPEN;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayFacts;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayVerdict;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Session;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.480: credit for doing the planned day — the rules table of the spec. */
class DayRewardRulesTest {

    private static final LocalDate D = LocalDate.of(2026, 12, 14);

    private static DayFacts full() {
        return new DayFacts(D, false, DONE, DONE, 4, true, 2000, 2000, 150, 140, List.of(new Session("gym", false, true)));
    }

    private static DayFacts with(java.util.function.UnaryOperator<DayFacts> f) {
        return f.apply(full());
    }

    @Test
    void aFullyDoneDayPaysOneCredit() {
        DayVerdict v = DayRewardRules.judge(full());
        assertThat(v.earnedTenths()).isEqualTo(10);
        assertThat(v.perfect()).isEqualTo(DONE);
        assertThat(v.item("chain-morning").tenths()).isEqualTo(1);
        assertThat(v.item("checkins").tenths()).isEqualTo(2);
    }

    @Test
    void threeCheckInsAreNotEnough() {
        DayVerdict v = DayRewardRules.judge(with(f -> f.withCheckins(3)));
        assertThat(v.item("checkins").status()).isEqualTo(OPEN);
        assertThat(v.item("checkins").detail()).isEqualTo("3 / 4 megvan");
        assertThat(v.perfect()).isEqualTo(OPEN);
        assertThat(v.earnedTenths()).isEqualTo(6);
    }

    @Test
    void foodNeedsKcalInBandAndProteinAtTarget() {
        assertThat(DayRewardRules.judge(with(f -> f.withFood(true, 2190, 2000, 140, 140))).item("food").status()).isEqualTo(DONE);
        assertThat(DayRewardRules.judge(with(f -> f.withFood(true, 2250, 2000, 160, 140))).item("food").status()).isEqualTo(OPEN);
        assertThat(DayRewardRules.judge(with(f -> f.withFood(true, 2000, 2000, 120, 140))).item("food").status()).isEqualTo(OPEN);
        // nothing logged: not done, not neutral
        assertThat(DayRewardRules.judge(with(f -> f.withFood(false, null, 2000, null, 140))).item("food").status()).isEqualTo(OPEN);
        // no protein target: kcal alone decides
        assertThat(DayRewardRules.judge(with(f -> f.withFood(true, 2000, 2000, 10, null))).item("food").status()).isEqualTo(DONE);
    }

    @Test
    void whatWasNotPlannedIsNotPartOfTheDay() {
        DayVerdict v = DayRewardRules.judge(with(f -> f.withChains(NONE, NONE).withSessions(List.of())));
        assertThat(v.item("chain-morning").status()).isEqualTo(NONE);
        assertThat(v.item("training").status()).isEqualTo(NONE);
        assertThat(v.perfect()).isEqualTo(DONE);
        assertThat(v.earnedTenths()).isEqualTo(6);
    }

    @Test
    void aReasonedSkipLeavesTheDayAndAMissedSessionDoesNot() {
        assertThat(DayRewardRules.judge(with(f -> f.withSessions(List.of(new Session("gym", true, null))))).perfect())
                .isEqualTo(DONE);
        DayVerdict missed = DayRewardRules.judge(with(f -> f.withSessions(
                List.of(new Session("gym", false, true), new Session("sport", false, false)))));
        assertThat(missed.item("training").status()).isEqualTo(OPEN);
        assertThat(missed.perfect()).isEqualTo(OPEN);
    }

    @Test
    void aKimeloDayIsNeutral() {
        DayVerdict v = DayRewardRules.judge(with(f -> f.withExcused(true)));
        assertThat(v.neutral()).isTrue();
        assertThat(v.earnedTenths()).isZero();
        assertThat(v.perfect()).isEqualTo(NONE);
    }

    @Test
    void theWeekNeedsEightyPercentOfItsNonNeutralDays() {
        List<DayVerdict> week = new ArrayList<>();
        for (int i = 0; i < 7; i++) {
            week.add(DayRewardRules.judge(i == 2 ? with(f -> f.withCheckins(0)) : full()));
        }
        assertThat(DayRewardRules.week(week).bonusTenths()).isEqualTo(10);
        week.set(3, DayRewardRules.judge(with(f -> f.withCheckins(0))));
        assertThat(DayRewardRules.week(week).bonusTenths()).isZero();
        // two kímélő days leave the count: 5 days, 4 perfect is enough
        week.set(5, DayRewardRules.judge(with(f -> f.withExcused(true))));
        week.set(6, DayRewardRules.judge(with(f -> f.withExcused(true))));
        week.set(3, DayRewardRules.judge(full()));
        assertThat(DayRewardRules.week(week).bonusTenths()).isEqualTo(10);
    }

    @Test
    void aWeekWithTooFewRealDaysPaysNothing() {
        List<DayVerdict> week = new ArrayList<>();
        for (int i = 0; i < 7; i++) {
            week.add(DayRewardRules.judge(i < 2 ? full() : with(f -> f.withExcused(true))));
        }
        assertThat(DayRewardRules.week(week).bonusTenths()).isZero();
    }
}
