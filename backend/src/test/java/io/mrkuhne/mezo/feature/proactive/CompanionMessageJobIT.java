package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import io.mrkuhne.mezo.feature.proactive.service.CompanionMessageJob;
import io.mrkuhne.mezo.feature.proactive.service.HydrationCheckpointJob;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * The daily-message tick (mezo-r36n9.574) and the hydration checkpoint, each behind its own switch. Invoked directly;
 * NOT @Transactional so the job's own transactions commit and ResetDatabase cleans up.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    // mezo-c9k4: the shared test profile now disables this cron by default (kill-switch
    // completeness) — this IT drives the job directly, so it re-enables it on its own context.
    "mezo.techcore.cron.feed-job.enabled=true",
    "mezo.techcore.cron.hydration-checkpoint-job.enabled=true"
})
class CompanionMessageJobIT extends AbstractIntegrationTest {

    @Autowired private CompanionMessageJob companionMessageJob;
    @Autowired private HydrationCheckpointJob hydrationCheckpointJob;
    @Autowired private CompanionMessageRepository companionMessageRepository;
    @Autowired private DailySummaryPopulator dailySummaryPopulator;
    @Autowired private UserPopulator userPopulator;
    @Autowired private SleepGoalPopulator sleepGoalPopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private WaterLogPopulator waterLogPopulator;

    /** The windows themselves are {@code DailyMessagesIT}; here the real clock only has to reach every user safely. */
    @Test
    void testTick_shouldNotGenerateTwice_whenTickedAgain() {
        UUID user = userPopulator.createUser("feedjob-idem@test.local").getId();
        dailySummaryPopulator.summary(user, LocalDate.now().minusDays(1), "Tegnap edzés volt.");

        companionMessageJob.tick();
        int rows = companionMessageRepository.findByCreatedByAndMessageDateOrderByGeneratedAtAsc(user, LocalDate.now()).size();
        companionMessageJob.tick();

        assertThat(rows).isLessThanOrEqualTo(1);
        assertThat(companionMessageRepository
            .findByCreatedByAndMessageDateOrderByGeneratedAtAsc(user, LocalDate.now())).hasSize(rows);
    }

    /**
     * Round 2 S2 (bd mezo-d58h.7.2): the 15:00 hydration checkpoint run. The job calls the
     * {@code LocalTime.now()} entry point, so the assertions must hold at ANY hour CI runs at:
     * a rest-day user NEVER gets a row (that gate is clock-independent), and a training-day row,
     * when the run does fall inside the waking day, carries the config eyebrow.
     */
    @Test
    void testRunHydrationCheckpoint_shouldNeverSpeakOnARestDay_andWriteAtMostOneRowOtherwise() {
        LocalDate today = LocalDate.now();
        UUID restDay = userPopulator.createUser("feedjob-hydration-rest@test.local").getId();
        sleepGoalPopulator.goal(restDay);
        waterLogPopulator.createWaterLog(restDay, today, 100);
        UUID trainingDay = userPopulator.createUser("feedjob-hydration-train@test.local").getId();
        sleepGoalPopulator.goal(trainingDay);
        trainPopulator.createGymSlot(trainingDay, today.getDayOfWeek().getValue() - 1, "18:00");
        waterLogPopulator.createWaterLog(trainingDay, today, 100);

        hydrationCheckpointJob.run();

        assertThat(companionMessageRepository.findByCreatedByAndMessageDateAndKind(
                restDay, today, CompanionMessageEntity.KIND_HYDRATION)).isEmpty();
        // Clock-dependent by nature: outside the waking day (a nightly CI run) the honest answer
        // is no row at all. What the job must guarantee at every hour is that IF it speaks, it
        // speaks correctly and exactly once — the fires-on-shortfall path itself is asserted with
        // an explicit clock in CompanionMessageHydrationIT.
        companionMessageRepository.findByCreatedByAndMessageDateAndKind(
                trainingDay, today, CompanionMessageEntity.KIND_HYDRATION)
                .ifPresent(m -> assertThat(m.getContent().eyebrow()).isEqualTo("Hidratáció"));
    }
}
