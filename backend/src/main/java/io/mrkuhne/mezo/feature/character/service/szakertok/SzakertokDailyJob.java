package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.feature.character.config.SzakertokProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * The Szakértők daily step (mezo-r36n9.362, builder's call 5), 05:40 owner time, per premium user: close finished
 * experiments, expire stale offers, then let an expert propose at most one new experiment. The proactive
 * {@code ExperimentJob} is off in production, so it cannot do the closing. Each step has its own try/catch so one
 * failure never blocks the next. Quiet: no notification.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.CHARACTER_SWITCH, FeaturesConfiguration.COMPANION_SWITCH,
        FeaturesConfiguration.PROACTIVE_SWITCH, FeaturesConfiguration.SZAKERTOK_JOB_SWITCH}, havingValue = "true")
public class SzakertokDailyJob {

    private final UserFanOut users;
    private final CouncilExperimentService experiments;
    private final SzakertokProposer proposer;
    private final SzakertokProperties properties;
    private final LearningPauseService learningPause;

    @Scheduled(cron = "${mezo.character.szakertok.cron}", zone = "${mezo.character.szakertok.zone}")
    public void run() {
        run(ZonedDateTime.now(ZoneId.of(properties.zone())));
    }

    /** The body at an explicit local time — package-visible so tests can pin the clock. */
    void run(ZonedDateTime now) {
        LocalDate today = now.toLocalDate();
        users.forEachPremiumUser("Szakértők daily step", user -> {
            UUID owner = user.getId();
            // "Most ne tanulj" (mezo-rrjxe): while learning is paused nothing is judged or proposed from the data —
            // only stale offers are dropped (maintenance). Closing resumes on the first morning after the pause.
            boolean paused = learningPause.current(owner).paused();
            if (!paused) {
                step("close", owner, () -> experiments.close(owner, today));
            }
            step("expire offers", owner, () -> experiments.expireOffers(owner, today));
            if (!paused) {
                step("propose experiment", owner, () -> proposer.proposeExperiment(owner, today));
            }
        });
    }

    private void step(String name, UUID owner, Runnable body) {
        try {
            body.run();
        } catch (RuntimeException e) {
            log.warn("Szakértők step '{}' failed for owner {}", name, owner, e);
        }
    }
}
