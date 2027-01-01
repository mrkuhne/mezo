package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Writes the stored texts again whose facts changed (mezo-r36n9.585). */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.FRESHNESS_JOB_SWITCH, havingValue = "true")
public class FreshnessJob {

    private final FreshnessGate gate;

    @Scheduled(fixedDelayString = "${mezo.techcore.cron.freshness-job.delay:PT1M}",
        initialDelayString = "${mezo.techcore.cron.freshness-job.delay:PT1M}")
    public void rewriteDue() {
        gate.rewriteDue();
    }
}
