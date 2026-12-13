package io.mrkuhne.mezo.feature.atlas.experiment.service;

import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.service.MetricDomain;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.MetricSeriesService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Reads the owner's day series for the intelligence layer: through the existing {@link MetricSeriesService}, without the
 * days the owner paused learning on ("Most ne tanulj"), and only for data domains he allows Atlas to read.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ExperimentSeriesReader {

    private final MetricSeriesService metricSeries;
    private final LearningPauseService learningPause;
    private final AtlasDataUseService dataUse;

    /**
     * The metric's values in {@code [from, to]}, paused days removed; a missing day is absent, never a zero. Empty when
     * the owner switched the metric's data domain off.
     */
    public Map<LocalDate, Double> series(UUID owner, MetricKey metric, LocalDate from, LocalDate to) {
        if (!allowed(owner, metric)) {
            return new LinkedHashMap<>();
        }
        Map<LocalDate, Double> raw = metricSeries.series(owner, metric, from, to);
        Set<LocalDate> paused = learningPause.pausedDays(owner, from, to);
        Map<LocalDate, Double> out = new LinkedHashMap<>();
        raw.forEach((day, value) -> {
            if (value != null && Double.isFinite(value) && !paused.contains(day)) {
                out.put(day, value);
            }
        });
        return out;
    }

    /** May Atlas read this metric's data domain for the owner (the data-use consent)? */
    public boolean allowed(UUID owner, MetricKey metric) {
        String domain = dataDomain(metric);
        return "none".equals(domain) || dataUse.allowed(owner, domain);
    }

    /** The consent domain a metric belongs to (see {@link AtlasDataUseService#DOMAINS}). */
    public static String dataDomain(MetricKey metric) {
        return switch (metric) {
            case RESTING_HR, HRV_MS -> "recovery";
            case HABITS_DONE, RITUAL_CLOSED, DAILY_XP -> "habits";
            case TEXT_MOOD, TEXT_ENERGY, TEXT_STRESS, TEXT_SOCIAL_CONTACT -> "journal";
            case SOCIAL_MENTIONS -> "people";
            default -> domainOf(metric.domain());
        };
    }

    private static String domainOf(MetricDomain domain) {
        return switch (domain) {
            case SLEEP -> "sleep";
            case TRAIN -> "training";
            case FUEL -> "nutrition";
            case BODY -> "body";
            case MIND -> "mood";
            default -> "none";
        };
    }
}
