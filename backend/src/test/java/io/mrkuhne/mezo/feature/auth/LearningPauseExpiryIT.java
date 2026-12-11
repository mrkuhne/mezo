package io.mrkuhne.mezo.feature.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;

import io.mrkuhne.mezo.feature.appnotification.repository.AppNotificationRepository;
import io.mrkuhne.mezo.feature.auth.entity.LearningPauseEntity;
import io.mrkuhne.mezo.feature.auth.repository.LearningPauseRepository;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseExpiryJob;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

/**
 * "Most ne tanulj" (mezo-rrjxe, T16): the sweep stamps an expired timed pause and says "Újra figyelek" once; an
 * open-ended pause gets exactly one 3-day reminder; a young open pause and a still-running timed pause are left
 * alone. Not class-level transactional - the notification emitter runs REQUIRES_NEW.
 */
@TestPropertySource(properties = "mezo.techcore.cron.learning-pause-expiry-job.enabled=true")
class LearningPauseExpiryIT extends AbstractIntegrationTest {

    @Autowired private LearningPauseExpiryJob job;
    @Autowired private LearningPauseRepository pauses;
    @Autowired private AppNotificationRepository notifications;
    @Autowired private PausePopulator pausePopulator;
    @Autowired private UserPopulator users;

    private long count(UUID owner, String kind) {
        return notifications.findByCreatedByAndReadAtIsNullAndDeletedFalse(owner).stream()
                .filter(n -> kind.equals(n.getKind())).count();
    }

    @Test
    void anExpiredTimedPauseIsStampedAndAnnouncedOnce() {
        UUID owner = users.createUser().getId();
        Instant now = Instant.now();
        LearningPauseEntity p = pausePopulator.timedUnswept(owner, now.minus(5, ChronoUnit.HOURS),
                now.minus(1, ChronoUnit.HOURS));

        job.sweep(now);
        job.sweep(now.plusSeconds(60));

        LearningPauseEntity after = pauses.findById(p.getId()).orElseThrow();
        // Postgres rounds to micros; the populated entity carries the JVM clock's nanos (Linux CI).
        assertThat(after.getEndedAt()).isCloseTo(p.getPlannedEndAt(), within(1, ChronoUnit.MICROS));
        assertThat(after.getEndReason()).isEqualTo(LearningPauseEntity.END_EXPIRED);
        assertThat(count(owner, "learning_resumed")).isEqualTo(1);
    }

    @Test
    void anOpenEndedPauseGetsOneReminderAfterThreeDays_andAYoungOneNone() {
        UUID old = users.createUser().getId();
        UUID young = users.createUser().getId();
        Instant now = Instant.now();
        LearningPauseEntity oldPause = pausePopulator.open(old, now.minus(4, ChronoUnit.DAYS));
        pausePopulator.open(young, now.minus(1, ChronoUnit.DAYS));
        UUID running = users.createUser().getId();
        pausePopulator.timedUnswept(running, now.minus(1, ChronoUnit.HOURS), now.plus(2, ChronoUnit.HOURS));

        job.sweep(now);
        job.sweep(now.plusSeconds(600));

        assertThat(count(old, "learning_pause_reminder")).isEqualTo(1);
        assertThat(pauses.findById(oldPause.getId()).orElseThrow().getRemindedAt()).isNotNull();
        assertThat(pauses.findById(oldPause.getId()).orElseThrow().getEndedAt()).isNull();
        assertThat(count(young, "learning_pause_reminder")).isZero();
        assertThat(count(running, "learning_resumed")).isZero();
        assertThat(pauses.findOpen(running)).isPresent();
    }
}
