package io.mrkuhne.mezo.feature.companion.flags.service;

import io.mrkuhne.mezo.feature.lifelog.port.FactChangeListener;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * W5.1 on-write evaluation (bd mezo-b3pp.18, spec §9.1), on the shared change signal since mezo-r36n9.585: whatever he
 * logs is looked at within seconds, not only a check-in or a night. It is off the request thread, so the evaluator can
 * never delay or fail his save, and it asks no model. The hourly {@code FlagSweepJob} covers the windows that are
 * crossed by time alone; both call the same {@link FlagService}, differing only in {@code source}.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FlagEvaluationListener implements FactChangeListener {

    private final FlagService flagService;

    @Override
    public void onFactsChanged(FactsChangedEvent event) {
        flagService.evaluateAndLog(event.userId(), FlagKey.SOURCE_WRITE);
    }
}
