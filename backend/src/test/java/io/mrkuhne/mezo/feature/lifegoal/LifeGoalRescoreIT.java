package io.mrkuhne.mezo.feature.lifegoal;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifegoal.entity.LifeGoalEntity;
import io.mrkuhne.mezo.feature.lifegoal.entity.LifeGoalPillarDayEntity;
import io.mrkuhne.mezo.feature.lifegoal.entity.LifeGoalPillarEntity;
import io.mrkuhne.mezo.feature.lifegoal.entity.PillarRuleJson;
import io.mrkuhne.mezo.feature.lifegoal.entity.PillarSourceJson;
import io.mrkuhne.mezo.feature.lifegoal.repository.LifeGoalPillarDayRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.ChangeSignal;
import io.mrkuhne.mezo.support.populator.LifeGoalPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;

/**
 * A late log and the life goals (mezo-r36n9.585). The nightly run scores the last three closed days only, so what he
 * logged or corrected about an earlier one never reached the goal's history.
 */
@Import(ChangeSignal.class)
class LifeGoalRescoreIT extends AbstractIntegrationTest {

    @Autowired private LifeGoalPopulator goals;
    @Autowired private UserPopulator users;
    @Autowired private WaterLogPopulator water;
    @Autowired private SleepLogPopulator sleeps;
    @Autowired private LifeGoalPillarDayRepository days;
    @Autowired private ChangeSignal signal;

    private final LocalDate today = LocalDate.now();
    private UUID owner;

    @BeforeEach
    void setUp() {
        owner = users.createUser().getId();
        signal.forgetEarlier();
    }

    @Test
    void lateLogRescoresThatLifeGoalDay() {
        LifeGoalPillarEntity pillar = waterPillar("active");
        goals.pillarDay(pillar, today.minusDays(14), "no_data");
        goals.pillarDay(pillar, today.minusDays(10), "no_data");

        water.createWaterLog(owner, today.minusDays(14), 40);
        signal.tell();

        assertThat(status(pillar, 14)).isEqualTo("hit");
        assertThat(day(pillar, 14).getValue()).isEqualByComparingTo("40");
        assertThat(status(pillar, 10)).as("another day").isEqualTo("no_data");
    }

    /** What a day is worth may rest on the days before it, so the later ones are looked at too. */
    @Test
    void theLaterDaysOfAnAverageAreRescoredToo() {
        LifeGoalPillarEntity pillar = goals.sleepPillar(goals.goal(owner, "active"));
        goals.pillarDay(pillar, today.minusDays(6), "no_data");

        for (int back = 12; back >= 6; back--) {
            sleeps.createSleepLog(owner, today.minusDays(back), new BigDecimal("7.5"), 8);
        }
        signal.tell();
        assertThat(status(pillar, 6)).isEqualTo("hit");

        sleeps.createSleepLog(owner, today.minusDays(5), new BigDecimal("7.5"), 8);
        signal.tell();
        assertThat(days.findByPillarIdAndDayAndDeletedFalse(pillar.getId(), today.minusDays(5)))
            .as("a day nobody scored yet is scored when it is read").isEmpty();
    }

    @Test
    void whatIsOlderThanTwoWeeksStays() {
        LifeGoalPillarEntity pillar = waterPillar("active");
        goals.pillarDay(pillar, today.minusDays(15), "no_data");

        water.createWaterLog(owner, today.minusDays(15), 40);
        signal.tell();

        assertThat(status(pillar, 15)).isEqualTo("no_data");
    }

    @Test
    void aGoalHeParkedKeepsItsHistory() {
        LifeGoalPillarEntity pillar = waterPillar("parked");
        goals.pillarDay(pillar, today.minusDays(5), "no_data");

        water.createWaterLog(owner, today.minusDays(5), 40);
        signal.tell();

        assertThat(status(pillar, 5)).isEqualTo("no_data");
    }

    private LifeGoalPillarEntity waterPillar(String status) {
        LifeGoalEntity goal = goals.goal(owner, status);
        return goals.pillar(goal, "Víz", "habit",
            new PillarSourceJson("metric", "DAILY_WATER_ML", null, null, null, null),
            new PillarRuleJson(new BigDecimal("30"), "gte", 4, null, null, null, null, null, null, null));
    }

    private LifeGoalPillarDayEntity day(LifeGoalPillarEntity pillar, int back) {
        return days.findByPillarIdAndDayAndDeletedFalse(pillar.getId(), today.minusDays(back)).orElseThrow();
    }

    private String status(LifeGoalPillarEntity pillar, int back) {
        return day(pillar, back).getStatus();
    }
}
