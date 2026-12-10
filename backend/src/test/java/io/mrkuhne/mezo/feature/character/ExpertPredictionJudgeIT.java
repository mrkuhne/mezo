package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.character.service.szakertok.ExpertPredictionJudge;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PredictionPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/** CODE judges the experts' predictions (Szakértők S3): hit, miss, expired by condition, wait-then-expire. */
@ActiveProfiles("companion-fake")
class ExpertPredictionJudgeIT extends AbstractIntegrationTest {

    /** The predicted day; a fixed past date so „today” is always after the window. */
    private static final LocalDate DAY = LocalDate.of(2026, 12, 1);

    @Autowired private ExpertPredictionJudge judge;
    @Autowired private PredictionRepository predictions;
    @Autowired private PredictionPopulator predictionPopulator;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private UserPopulator userPopulator;
    @Autowired private io.mrkuhne.mezo.support.populator.PausePopulator pausePopulator;

    private UUID owner() {
        return userPopulator.createUser("judge-" + UUID.randomUUID() + "@test.local").getId();
    }

    private PredictionEntity reload(PredictionEntity p) {
        return predictions.findById(p.getId()).orElseThrow();
    }

    @Test
    void testJudge_shouldValidate_whenTargetHolds() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);
        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("6.1"), 5);

        int resolved = judge.judge(owner, DAY.plusDays(1));

        assertThat(resolved).isEqualTo(1);
        PredictionEntity done = reload(p);
        assertThat(done.getStatus()).isEqualTo("validated");
        assertThat(done.getActual()).isEqualTo("mért: 6,1 óra");
        assertThat(done.getResolvedAt()).isNotNull();
    }

    @Test
    void testJudge_shouldMiss_whenTargetFails() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);
        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("7.4"), 5);

        judge.judge(owner, DAY.plusDays(1));

        assertThat(reload(p).getStatus()).isEqualTo("missed");
        assertThat(reload(p).getActual()).isEqualTo("mért: 7,4 óra");
    }

    @Test
    void testJudge_shouldMiss_whenValueEqualsTarget() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "gt", "7.0", DAY);
        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("7.0"), 5);

        judge.judge(owner, DAY.plusDays(1));

        assertThat(reload(p).getStatus()).isEqualTo("missed");
    }

    @Test
    void testJudge_shouldExpire_whenConditionFalse() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);
        // condition: sleep on the day before was under 6 — it was 7.5, so the prediction never counts
        predictionPopulator.withCondition(p, "sleep_avg", "lt", "6.0", DAY.minusDays(1));
        sleepLogPopulator.createSleepLog(owner, DAY.minusDays(1), new BigDecimal("7.5"), 5);
        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("6.1"), 5);

        judge.judge(owner, DAY.plusDays(1));

        assertThat(reload(p).getStatus()).isEqualTo("expired");
    }

    @Test
    void testJudge_shouldCount_whenConditionHappened() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);
        predictionPopulator.withCondition(p, "sleep_avg", "lt", "6.0", DAY.minusDays(1));
        sleepLogPopulator.createSleepLog(owner, DAY.minusDays(1), new BigDecimal("5.5"), 5);
        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("6.1"), 5);

        judge.judge(owner, DAY.plusDays(1));

        assertThat(reload(p).getStatus()).isEqualTo("validated");
    }

    @Test
    void testJudge_shouldWait_thenExpire_whenDataMissing() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);

        assertThat(judge.judge(owner, DAY.plusDays(1))).isZero();
        assertThat(reload(p).getStatus()).isEqualTo("pending");
        assertThat(judge.judge(owner, DAY.plusDays(3))).isZero();
        assertThat(reload(p).getStatus()).isEqualTo("pending");

        assertThat(judge.judge(owner, DAY.plusDays(4))).isEqualTo(1);
        assertThat(reload(p).getStatus()).isEqualTo("expired");
    }

    @Test
    void testJudge_shouldWait_whenConditionValueMissing() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);
        predictionPopulator.withCondition(p, "energy", "lt", "5", DAY.minusDays(1));
        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("6.1"), 5);

        judge.judge(owner, DAY.plusDays(1));
        assertThat(reload(p).getStatus()).isEqualTo("pending");

        judge.judge(owner, DAY.plusDays(4));
        assertThat(reload(p).getStatus()).isEqualTo("expired");
    }

    @Test
    void testJudge_shouldLeaveOtherOwnersAndOpenWindowsAlone() {
        UUID owner = owner();
        UUID other = owner();
        PredictionEntity open = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);
        PredictionEntity foreign = predictionPopulator.expert(other, "edzo", "sleep_avg", "lt", "6.5", DAY);
        sleepLogPopulator.createSleepLog(other, DAY, new BigDecimal("6.0"), 5);

        judge.judge(owner, DAY);   // window not closed yet (valid_to < today is false)

        assertThat(reload(open).getStatus()).isEqualTo("pending");
        assertThat(reload(foreign).getStatus()).isEqualTo("pending");
    }

    private void pauseDay(UUID owner, LocalDate day) {
        var zone = io.mrkuhne.mezo.feature.auth.service.LearningPauseService.ZONE;
        pausePopulator.closed(owner, day.atStartOfDay(zone).toInstant(), day.plusDays(1).atStartOfDay(zone).toInstant());
    }

    @Test
    void testJudge_shouldExpire_whenTheWholeWindowWasPaused() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);
        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("6.1"), 5);
        pauseDay(owner, DAY);

        assertThat(judge.judge(owner, DAY.plusDays(1))).isEqualTo(1);

        assertThat(reload(p).getStatus()).isEqualTo("expired");
    }

    @Test
    void testJudge_shouldIgnorePausedDaysOfAMultiDayWindow() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);
        p.setValidTo(DAY.plusDays(1));
        predictions.saveAndFlush(p);
        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("5.0"), 5);              // paused: ignored
        sleepLogPopulator.createSleepLog(owner, DAY.plusDays(1), new BigDecimal("8.0"), 5);  // counts alone
        pauseDay(owner, DAY);

        judge.judge(owner, DAY.plusDays(2));

        assertThat(reload(p).getStatus()).isEqualTo("missed");
        assertThat(reload(p).getActual()).isEqualTo("mért: 8,0 óra");
    }

    @Test
    void testJudge_shouldExpire_whenTheConditionDayWasPaused() {
        UUID owner = owner();
        PredictionEntity p = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", DAY);
        predictionPopulator.withCondition(p, "sleep_avg", "lt", "6.0", DAY.minusDays(1));
        sleepLogPopulator.createSleepLog(owner, DAY.minusDays(1), new BigDecimal("5.5"), 5);
        sleepLogPopulator.createSleepLog(owner, DAY, new BigDecimal("6.1"), 5);
        pauseDay(owner, DAY.minusDays(1));

        judge.judge(owner, DAY.plusDays(1));

        assertThat(reload(p).getStatus()).isEqualTo("expired");
    }
}
