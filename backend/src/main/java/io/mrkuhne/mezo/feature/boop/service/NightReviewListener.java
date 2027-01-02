package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepLogSavedEvent;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepNightCorrectedEvent;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.port.FactChangeListener;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.feature.wearable.config.WearableProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.EnumSet;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.Executor;
import java.util.concurrent.TimeUnit;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.core.task.AsyncTaskExecutor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * The night reaching the server starts its evaluation (mezo-r36n9.595), so the sleep page finds it written. Under the
 * morning message's switch: both are words made without him asking. The page asks for it itself if this is lost.
 */
@Slf4j
@Component
@ConditionalOnProperty(name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.FEED_JOB_SWITCH},
    havingValue = "true")
public class NightReviewListener implements FactChangeListener {

    /**
     * What the hours before the night are told from, and tonight's bedtime (mezo-r36n9.634). The night itself is not
     * here: its own two events start the writing.
     */
    private static final Set<FactType> EVENING = EnumSet.of(FactType.DAYTIME_SLEEP, FactType.MEAL, FactType.WATER,
        FactType.SPORT, FactType.GYM, FactType.RUN, FactType.WATCH_WORKOUT, FactType.DAILY_METRIC, FactType.DAY_MARKER,
        FactType.CHECK_IN, FactType.DAY_ADJUSTMENT);

    /** One sync sends the night first, then the workouts and the pulse: the words wait for the whole evening. */
    private static final int REST_OF_THE_SYNC_SECONDS = 75;

    private final BoopNightService nights;
    private final UserFanOut users;
    private final AiCreditGate creditGate;
    private final Executor afterTheSync;
    private final ZoneId zone;

    NightReviewListener(BoopNightService nights, UserFanOut users, AiCreditGate creditGate,
                        @Qualifier("applicationTaskExecutor") AsyncTaskExecutor executor,
                        WearableProperties wearableProperties) {
        this.nights = nights;
        this.users = users;
        this.creditGate = creditGate;
        this.zone = ZoneId.of(wearableProperties.zone());
        this.afterTheSync = CompletableFuture.delayedExecutor(REST_OF_THE_SYNC_SECONDS, TimeUnit.SECONDS, executor);
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onNight(SleepLogSavedEvent event) {
        prepare(event.userId(), event.date());
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onCorrected(SleepNightCorrectedEvent event) {
        prepare(event.userId(), event.date());
    }

    /**
     * A nap, a meal or a workout of the evening can reach the server hours after the night (a ring that syncs late, a
     * meal he logs afterwards). The words are written again then, not when he opens the page; the service asks the
     * model only if what the words are made from is really another, and not more than its daily limit.
     */
    @Override
    public void onFactsChanged(FactsChangedEvent event) {
        if (concerns(event, LocalDate.now(zone))) {
            // the day is read when the writing starts: just before midnight the night is no longer today's
            afterTheSync.execute(() -> write(event.userId(), LocalDate.now(zone)));
        }
    }

    /** Whether something the evening before the night of {@code today} is told from may be another than it was. */
    static boolean concerns(FactsChangedEvent event, LocalDate today) {
        return event.touches(EVENING::contains, today.minusDays(1), today);
    }

    private void prepare(UUID userId, LocalDate date) {
        if (!date.equals(LocalDate.now(zone))) {
            return;
        }
        afterTheSync.execute(() -> write(userId, date));
    }

    /** As the morning message: only for an account the background AI runs for, and never a failure upwards. */
    void write(UUID userId, LocalDate date) {
        try {
            if (users.isActive(userId) && creditGate.allowsBackground(userId, CreditFeature.BASE_AI, date)) {
                nights.prepare(userId, date, Instant.now());
            }
        } catch (RuntimeException e) {
            log.warn("Night evaluation not started: {}", e.getMessage());
        }
    }
}
