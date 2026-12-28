package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDateTime;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Atlas's three messages of the day (mezo-r36n9.574): every few minutes, for every active user, whatever is due now and
 * missing. The rules and the cost cap live in {@link DailyMessageMaker}; one failing user never stops the run.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH,
                FeaturesConfiguration.FEED_JOB_SWITCH},
        havingValue = "true")
public class CompanionMessageJob {

    private final UserFanOut userFanOut;
    private final DailyMessageMaker maker;

    @Scheduled(cron = "${mezo.proactive.feed.tick-cron}")
    public void tick() {
        // the clock is read per user: a slow run must not start a message after its window
        userFanOut.forEachActiveUser("Daily messages", user -> maker.makeDue(user.getId(), LocalDateTime.now()));
    }
}
