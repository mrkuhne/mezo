package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Emberek S6 (mezo-06o0.8): the weekly one-sentence observation about the people around him, at dawn only — a plain read
 * must never start a model call. Its own switch since mezo-r36n9.574 (see {@link HydrationCheckpointJob}).
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH,
                FeaturesConfiguration.PEOPLE_OBSERVATION_JOB_SWITCH},
        havingValue = "true")
public class PeopleObservationJob {

    private final UserFanOut userFanOut;
    private final CompanionMessageGenerator companionMessageGenerator;

    @Scheduled(cron = "${mezo.proactive.feed.people-cron}")
    public void run() {
        LocalDate today = LocalDate.now();
        userFanOut.forEachActiveUser("People observation", user -> {
            try {
                companionMessageGenerator.generatePeopleObservation(user.getId(), today);
            } catch (Exception e) {
                log.warn("People-observation generation failed for user {} on {}", user.getId(), today, e);
            }
        });
    }
}
