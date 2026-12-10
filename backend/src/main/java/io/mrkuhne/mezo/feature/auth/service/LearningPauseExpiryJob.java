package io.mrkuhne.mezo.feature.auth.service;

import io.mrkuhne.mezo.feature.appnotification.domain.AppNotificationKind;
import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationEmitter;
import io.mrkuhne.mezo.feature.auth.entity.LearningPauseEntity;
import io.mrkuhne.mezo.feature.auth.repository.LearningPauseRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Duration;
import java.time.Instant;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * "Most ne tanulj" (mezo-rrjxe): the housekeeping of learning pauses. Every gate computes a pause's end
 * itself, so correctness never depends on this sweep - it only stamps the end of a timed pause, tells the owner
 * "Újra figyelek", and sends ONE gentle reminder when an open-ended pause is still on after three days.
 * Both notifications are feed-only (no push, so nothing rings at night).
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.LEARNING_PAUSE_EXPIRY_JOB_SWITCH, havingValue = "true")
public class LearningPauseExpiryJob {

    static final Duration REMINDER_AFTER = Duration.ofDays(3);

    private final LearningPauseRepository pauses;
    private final LearningPauseService service;
    private final AppNotificationEmitter notifications;

    @Scheduled(cron = "${mezo.techcore.cron.learning-pause-expiry-job.cron:0 */10 * * * *}")
    public void run() {
        sweep(Instant.now());
    }

    /** The tick body at an explicit time - public so tests can pin the clock. */
    public void sweep(Instant now) {
        for (LearningPauseEntity p : pauses.expiredOpen(now)) {
            try {
                service.close(p, p.getPlannedEndAt(), LearningPauseEntity.END_EXPIRED);
                notifications.tryEmit(p.getCreatedBy(), AppNotificationKind.LEARNING_RESUMED,
                        "Újra figyelek", "A szünet véget ért, innentől megint tanulok belőled.",
                        AppNotificationKind.LEARNING_RESUMED.deeplink(), p.getId(), "learning_resumed:" + p.getId());
            } catch (Exception e) {
                log.warn("Learning-pause expiry failed for pause {}", p.getId(), e);
            }
        }
        for (LearningPauseEntity p : pauses.openEndedOlderThan(now.minus(REMINDER_AFTER))) {
            try {
                // stamp first: a crash between the two steps must never produce a second reminder (the dedup key
                // on the notification is the second line of defence)
                service.markReminded(p, now);
                notifications.tryEmit(p.getCreatedBy(), AppNotificationKind.LEARNING_PAUSE_REMINDER,
                        "Még szünetel a tanulás", "Három napja nem tanulok belőled. Ha készen állsz, bekapcsolhatod újra.",
                        AppNotificationKind.LEARNING_PAUSE_REMINDER.deeplink(), p.getId(),
                        "learning_pause_reminder:" + p.getId());
            } catch (Exception e) {
                log.warn("Learning-pause reminder failed for pause {}", p.getId(), e);
            }
        }
    }
}
