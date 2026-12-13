package io.mrkuhne.mezo.feature.atlas.review.service;

import io.mrkuhne.mezo.feature.atlas.review.model.ReviewMetric;
import io.mrkuhne.mezo.feature.companion.service.DayScoreService;
import io.mrkuhne.mezo.feature.companion.service.MetricSeriesService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicLong;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * The one door of the review into the per-day series and the day scores. It counts every wide read it makes, so a test
 * can assert that a year costs a bounded number of reads (one per metric, never one per day).
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_REVIEW_SWITCH, havingValue = "true")
public class ReviewSeriesReader {

    private final ObjectProvider<MetricSeriesService> series;
    private final ObjectProvider<DayScoreService> dayScores;
    private final AtomicLong reads = new AtomicLong();

    /** The metric's per-day values in {@code [from, to]}; empty when the companion slice is off. A day without data has no entry. */
    public Map<LocalDate, Double> series(UUID owner, ReviewMetric metric, LocalDate from, LocalDate to) {
        MetricSeriesService service = series.getIfAvailable();
        if (service == null || to.isBefore(from)) {
            return new TreeMap<>();
        }
        reads.incrementAndGet();
        return new TreeMap<>(service.series(owner, metric.key(), from, to));
    }

    /** Day scores (0..100, null when the day cannot be scored) in {@code [from, to]}; empty when the companion slice is off. */
    public List<DayScoreService.DayScore> dayScores(UUID owner, LocalDate from, LocalDate to) {
        DayScoreService service = dayScores.getIfAvailable();
        if (service == null || to.isBefore(from)) {
            return List.of();
        }
        reads.incrementAndGet();
        return service.scores(owner, from, to);
    }

    /** How many wide reads this bean made since the server started. */
    public long reads() {
        return reads.get();
    }
}
