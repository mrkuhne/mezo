package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Looks for changes every few seconds, and tidies the old entries at night (mezo-r36n9.585). */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.FACT_CHANGE_JOB_SWITCH, havingValue = "true")
public class FactChangeJob {

    private final FactChangeDispatcher dispatcher;

    @Scheduled(fixedDelayString = "${mezo.techcore.cron.fact-change-job.delay:PT5S}")
    public void dispatch() {
        dispatcher.dispatch();
    }

    @Scheduled(cron = "${mezo.techcore.cron.fact-change-job.compact-cron:0 50 3 * * *}", zone = "Europe/Budapest")
    public void compact() {
        log.info("Compacted {} old change entries", dispatcher.compact());
    }
}
