package io.mrkuhne.mezo.feature.lifegoal.service;

import io.mrkuhne.mezo.feature.lifelog.port.FactChangeListener;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.SortedSet;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * A late log reaches the history of his life goals (mezo-r36n9.585). The nightly job scores the last three closed days
 * again; what he logs or corrects about an earlier one, up to two weeks back, is scored again when it arrives.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.LIFEGOAL_SWITCH, havingValue = "true")
public class LifeGoalRescoreListener implements FactChangeListener {

    /** As far back as the closed day's own texts are written again. */
    private static final int LATE_LOG_DAYS = 14;

    private final LifeGoalProgressService progressService;

    @Override
    public void onFactsChanged(FactsChangedEvent event) {
        LocalDate today = LocalDate.now();
        LocalDate yesterday = today.minusDays(1);
        SortedSet<LocalDate> days = event.days(type -> true, today.minusDays(LATE_LOG_DAYS), yesterday);
        if (!days.isEmpty()) {
            progressService.rescore(event.userId(), days.first(), yesterday);
        }
    }
}
