package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.service.MetricWindowEvaluator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** mezo-r36n9.457: the week's own value behind a number-based weekly prediction (thin weeks give no value). */
class MetricWindowValueIT extends AbstractIntegrationTest {

    private static final LocalDate MON = LocalDate.of(2026, 6, 22);
    private static final LocalDate SUN = LocalDate.of(2026, 6, 28);

    @Autowired private MetricWindowEvaluator evaluator;
    @Autowired private UserPopulator userPopulator;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private WeightLogPopulator weightLogPopulator;
    @Autowired private TrainPopulator trainPopulator;

    private UUID user(String name) {
        return userPopulator.createUser(name + "@test.local").getId();
    }

    private void nights(UUID user, String... hours) {
        for (int i = 0; i < hours.length; i++) {
            sleepLogPopulator.createSleepLog(user, MON.plusDays(i), new BigDecimal(hours[i]), null);
        }
    }

    @Test
    void testWindowValue_sleepMean_whenFourNights() {
        UUID u = user("mwv-sleep4");
        nights(u, "6", "7", "7", "8");
        assertThat(evaluator.windowValue(u, PredictionEntity.METRIC_SLEEP_AVG, MON, SUN))
                .isEqualByComparingTo("7.000");
    }

    @Test
    void testWindowValue_null_whenThreeNights() {
        UUID u = user("mwv-sleep3");
        nights(u, "6", "7", "8");
        assertThat(evaluator.windowValue(u, PredictionEntity.METRIC_SLEEP_AVG, MON, SUN)).isNull();
    }

    @Test
    void testWindowValue_weightNull_whenOneWeighIn() {
        UUID u = user("mwv-weight1");
        weightLogPopulator.createWeightLog(u, MON.plusDays(2), new BigDecimal("82.0"));
        assertThat(evaluator.windowValue(u, PredictionEntity.METRIC_WEIGHT_TREND, MON, SUN)).isNull();
        weightLogPopulator.createWeightLog(u, MON.plusDays(4), new BigDecimal("81.0"));
        assertThat(evaluator.windowValue(u, PredictionEntity.METRIC_WEIGHT_TREND, MON, SUN))
                .isEqualByComparingTo("81.500");
    }

    /** mezo-r36n9.461 (owner 2026-12-14: „számítson”): a sport session counts as a workout day, a day counts once. */
    @Test
    void testWindowValue_workoutsCountSportDays() {
        UUID u = user("mwv-sport");
        WorkoutSessionEntity template = trainPopulator.createTemplateDay(u, trainPopulator.createActiveMeso(u).getId(), "Hét");
        trainPopulator.createWorkoutInstance(u, template, MON, "completed");
        trainPopulator.createSportSession(u, MON.plusDays(1));
        trainPopulator.createWorkoutInstance(u, template, MON.plusDays(2), "completed");
        trainPopulator.createSportSession(u, MON.plusDays(2));
        trainPopulator.createSportSession(u, MON.plusDays(4), "walking", null, null, "3"); // a walk is no workout
        trainPopulator.createSportSession(u, MON.plusDays(9));   // next week: outside the window
        assertThat(evaluator.windowValue(u, "training_volume", MON, MON.plusDays(6))).isEqualByComparingTo("3");
    }

    @Test
    void testWindowValue_workoutsZero_whenNoneDone() {
        UUID u = user("mwv-workouts0");
        assertThat(evaluator.windowValue(u, PredictionEntity.METRIC_TRAINING_VOLUME, MON, SUN))
                .isEqualByComparingTo(BigDecimal.ZERO);
        assertThat(evaluator.windowValue(u, "unknown", MON, SUN)).isNull();
    }

    @Test
    void testEvaluate_unchanged() {
        UUID u = user("mwv-evaluate");
        sleepLogPopulator.createSleepLog(u, MON.minusDays(3), new BigDecimal("6.0"), null);
        sleepLogPopulator.createSleepLog(u, MON.plusDays(1), new BigDecimal("7.0"), null);
        MetricWindowEvaluator.Verdict v = evaluator.evaluate(u, PredictionEntity.METRIC_SLEEP_AVG,
                MON, SUN, MON.minusDays(7), MON.minusDays(1));
        assertThat(v.direction()).isEqualTo(PredictionEntity.DIRECTION_UP);
        assertThat(v.actualText()).isEqualTo("átlag 7.0 h vs 6.0 h (+1.0)");
    }
}
