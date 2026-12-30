package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepLogSavedEvent;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepNightCorrectedEvent;
import io.mrkuhne.mezo.feature.proactive.config.ProactiveProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.Executor;
import java.util.concurrent.TimeUnit;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * The night reaching the server starts the morning message (mezo-r36n9.574), so it is there when he opens the app instead
 * of up to ten minutes later. It waits a moment for the day's brief, which the same app opening makes, and never holds up
 * the sleep request. The job ({@link CompanionMessageJob}) makes the message if this is lost.
 */
@Component
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH,
                FeaturesConfiguration.FEED_JOB_SWITCH},
        havingValue = "true")
public class NightArrivedListener {

    private final DailyMessageMaker maker;
    private final UserFanOut users;
    private final Executor afterTheBrief;

    public NightArrivedListener(DailyMessageMaker maker, UserFanOut users, ProactiveProperties properties,
            @Qualifier("applicationTaskExecutor") Executor executor) {
        this.maker = maker;
        this.users = users;
        this.afterTheBrief = CompletableFuture.delayedExecutor(
            properties.feed().nightDelaySeconds(), TimeUnit.SECONDS, executor);
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onNight(SleepLogSavedEvent event) {
        if (event.date().equals(LocalDate.now()) && users.isActive(event.userId())) {
            afterTheBrief.execute(() -> LlmActorContext.runAs(event.userId(),
                () -> maker.makeDue(event.userId(), LocalDateTime.now())));
        }
    }

    /** The night the morning message was made from was wrong: it is written again from the right one (mezo-r36n9.595). */
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onCorrected(SleepNightCorrectedEvent event) {
        if (event.date().equals(LocalDate.now()) && users.isActive(event.userId())) {
            afterTheBrief.execute(() -> LlmActorContext.runAs(event.userId(),
                () -> maker.remakeMorning(event.userId(), LocalDateTime.now())));
        }
    }
}
