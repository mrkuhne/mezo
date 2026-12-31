package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepLogSavedEvent;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepNightCorrectedEvent;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * The night reaching the server starts its evaluation (mezo-r36n9.595), so the sleep page finds it written. Under the
 * morning message's switch: both are words made without him asking. The page asks for it itself if this is lost.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.FEED_JOB_SWITCH},
    havingValue = "true")
public class NightReviewListener {

    /** One sync sends the night first, then the workouts and the pulse: the words wait for the whole evening. */
    private static final int REST_OF_THE_SYNC_SECONDS = 75;

    private final BoopNightService nights;
    private final UserFanOut users;

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onNight(SleepLogSavedEvent event) {
        prepare(event.userId(), event.date());
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onCorrected(SleepNightCorrectedEvent event) {
        prepare(event.userId(), event.date());
    }

    private void prepare(UUID userId, LocalDate date) {
        if (!date.equals(LocalDate.now())) {
            return;
        }
        CompletableFuture.delayedExecutor(REST_OF_THE_SYNC_SECONDS, TimeUnit.SECONDS).execute(() -> {
            if (users.isActive(userId)) {
                nights.prepare(userId, date, Instant.now());
            }
        });
    }
}
