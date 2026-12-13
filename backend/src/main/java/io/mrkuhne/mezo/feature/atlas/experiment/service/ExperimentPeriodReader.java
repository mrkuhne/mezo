package io.mrkuhne.mezo.feature.atlas.experiment.service;

import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentRepository;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentResultService.Computed;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentResultService.MetricStats;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The owner's personal experiments that ENDED inside a period, with the result the experiment screen itself computes —
 * what a period review shows (mezo-r36n9.420, cross-feature: experiment → result → review). Read-only; the numbers come
 * from {@link ExperimentResultService}, so the review and the experiment can never disagree.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_EXPERIMENT_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class ExperimentPeriodReader {

    /** One metric of a finished experiment: its own-baseline mean against the mean during the protocol. */
    public record Signal(String key, Double before, Double after, int nBefore, int nAfter, Double cliffsDelta) {
    }

    /** One finished experiment. {@code decision} is the owner's own (keep, drop, extend, repeat) or null. */
    public record Finished(UUID id, String title, String hypothesis, LocalDate from, LocalDate to, String verdict,
                           double adherence, String decision, String metric, List<Signal> signals) {
    }

    /**
     * One personal experiment as another feature may show it. {@code state} is running, completed or aborted;
     * {@code verdict} is set once it is completed; {@code metrics} are wire keys, the primary one first.
     */
    public record Known(UUID id, String title, String hypothesis, String state, String verdict, String decision,
                        LocalDate from, LocalDate to, UUID sourcePatternId, List<String> metrics, Instant createdAt,
                        Instant decidedAt) {
    }

    private final AtlasExperimentRepository experiments;
    private final ExperimentResultService results;

    /** Every personal experiment of the owner, newest first. */
    @Transactional(readOnly = true)
    public List<Known> known(UUID owner) {
        return experiments.findByCreatedByAndDeletedFalseOrderByStartDateDescCreatedAtDesc(owner).stream()
            .map(e -> known(owner, e)).toList();
    }

    @Transactional(readOnly = true)
    public Optional<Known> known(UUID owner, UUID id) {
        return experiments.findByIdAndCreatedByAndDeletedFalse(id, owner).map(e -> known(owner, e));
    }

    private Known known(UUID owner, AtlasExperimentEntity e) {
        Computed c = results.compute(owner, e);
        List<String> metrics = new ArrayList<>();
        String primary = e.getMetrics().primary();
        if (primary != null) {
            metrics.add(primary);
        }
        ExperimentCatalogService.atlasMetricKeys(e).stream().filter(m -> !metrics.contains(m)).forEach(metrics::add);
        return new Known(e.getId(), e.getTitle(), e.getHypothesis(), c.status(), "completed".equals(c.status()) ? c.verdict() : null,
            e.getDecision(), e.from(), e.to(), e.getSourcePatternId(), metrics, e.getCreatedAt(), e.getDecidedAt());
    }

    @Transactional(readOnly = true)
    public List<Finished> finishedWithin(UUID owner, LocalDate from, LocalDate to) {
        List<Finished> out = new ArrayList<>();
        for (AtlasExperimentEntity e : experiments.findByCreatedByAndDeletedFalseOrderByStartDateDescCreatedAtDesc(owner)) {
            if (e.is(AtlasExperimentEntity.STATUS_ABORTED) || e.to().isBefore(from) || e.to().isAfter(to)) {
                continue; // an aborted experiment has no result; one that ends outside the period belongs to another review
            }
            Computed c = results.compute(owner, e);
            if (!"completed".equals(c.status())) {
                continue;
            }
            List<Signal> signals = new ArrayList<>();
            for (MetricStats m : c.metrics()) {
                signals.add(new Signal(m.key().name(), m.baselineMean(), m.duringMean(), m.baseline().size(), m.during().size(),
                    m.delta()));
            }
            out.add(new Finished(e.getId(), e.getTitle(), e.getHypothesis(), e.from(), e.to(), c.verdict(), c.adherence(),
                e.getDecision(), c.primary().key().name(), signals));
        }
        return out;
    }
}
