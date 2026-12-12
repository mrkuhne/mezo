package io.mrkuhne.mezo.feature.atlas.experiment.service;

import io.mrkuhne.mezo.api.dto.AtlasExperimentOverlap;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.experiment.MetricLabels;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.ExperimentMetricsJson;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentRepository;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentEntity;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentResultJson;
import io.mrkuhne.mezo.feature.season.repository.SeasonExperimentRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Reads the experiments other features own (season, council, proactive) into the Atlas view, read-only, and answers
 * "which other experiments share a metric with this one". Nothing here writes.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_EXPERIMENT_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class ExperimentCatalogService {

    public static final String SOURCE_ATLAS = "atlas";
    public static final String SOURCE_SEASON = "season";
    public static final String SOURCE_COUNCIL = "council";
    public static final String SOURCE_PROACTIVE = "proactive";

    /** The season's fixed watched signals as metric wire keys (the signal without a metric, deep sleep, is left out). */
    private static final List<String> SEASON_METRICS = List.of(
        "sleep-duration-h", "hrv-ms", "resting-hr", "checkin-energy", "checkin-mood", "checkin-rested");

    /** An experiment another feature owns, reduced to what the Atlas view shows. */
    public record Foreign(UUID id, String source, String title, String hypothesis, String protocol,
                          List<String> metrics, String status, LocalDate from, LocalDate to, Integer plannedDays,
                          String verdict, String decision, UUID sourcePatternId) {
    }

    private final AtlasExperimentRepository atlasExperiments;
    private final SeasonExperimentRepository seasonExperiments;
    private final ExperimentRepository proactiveExperiments;
    private final OwnerToday ownerToday;
    private final AtlasLanguage language;

    /** Season, council and proactive experiments of the owner that are running or finished. */
    @Transactional(readOnly = true)
    public List<Foreign> foreign(UUID owner) {
        List<Foreign> out = new ArrayList<>();
        for (String status : List.of(SeasonExperimentEntity.STATUS_RUNNING, SeasonExperimentEntity.STATUS_DONE)) {
            for (SeasonExperimentEntity e : seasonExperiments.findByCreatedByAndStatus(owner, status)) {
                out.add(fromSeason(e));
            }
        }
        proactiveExperiments.findByCreatedByAndStatusInOrderByGeneratedAtDesc(owner,
            List.of(ExperimentEntity.STATUS_ACTIVE, ExperimentEntity.STATUS_COMPLETED)).forEach(e -> out.add(fromProactive(e)));
        return out;
    }

    /** Running experiments of any source that watch one of the metrics (wire keys); the atlas one {@code except} is skipped. */
    @Transactional(readOnly = true)
    public List<AtlasExperimentOverlap> runningSharing(UUID owner, Collection<String> metrics, UUID except) {
        LocalDate today = ownerToday.today();
        List<AtlasExperimentOverlap> out = new ArrayList<>();
        for (AtlasExperimentEntity e : atlasExperiments.findByCreatedByAndStatusInAndDeletedFalse(owner,
            List.of(AtlasExperimentEntity.STATUS_RUNNING))) {
            if (e.getId().equals(except) || today.isAfter(e.to())) {
                continue;
            }
            overlap(out, e.getId(), SOURCE_ATLAS, e.getTitle(), atlasMetricKeys(e), metrics);
        }
        for (Foreign f : foreign(owner)) {
            if ("running".equals(f.status())) {
                overlap(out, f.id(), f.source(), f.title(), f.metrics(), metrics);
            }
        }
        return out;
    }

    /** Experiments of any status whose window intersects {@code [from, to]} and that share a metric (the result's confounder). */
    @Transactional(readOnly = true)
    public List<AtlasExperimentOverlap> sharingWithin(UUID owner, Collection<String> metrics, LocalDate from, LocalDate to,
                                                      UUID except) {
        List<AtlasExperimentOverlap> out = new ArrayList<>();
        for (AtlasExperimentEntity e : atlasExperiments.findByCreatedByAndDeletedFalseOrderByStartDateDescCreatedAtDesc(owner)) {
            if (e.getId().equals(except) || e.from().isAfter(to) || e.to().isBefore(from)) {
                continue;
            }
            overlap(out, e.getId(), SOURCE_ATLAS, e.getTitle(), atlasMetricKeys(e), metrics);
        }
        for (Foreign f : foreign(owner)) {
            if (f.from() != null && f.to() != null && !f.from().isAfter(to) && !f.to().isBefore(from)) {
                overlap(out, f.id(), f.source(), f.title(), f.metrics(), metrics);
            }
        }
        return out;
    }

    public static List<String> atlasMetricKeys(AtlasExperimentEntity e) {
        return e.getMetrics().itemsOrEmpty().stream().map(ExperimentMetricsJson.Item::metric).toList();
    }

    private static void overlap(List<AtlasExperimentOverlap> out, UUID id, String source, String title,
                                List<String> theirs, Collection<String> mine) {
        Set<String> wanted = Set.copyOf(mine);
        List<String> shared = theirs.stream().filter(wanted::contains).distinct().toList();
        if (!shared.isEmpty()) {
            out.add(AtlasExperimentOverlap.builder().experimentId(id).title(title).source(source).metrics(shared).build());
        }
    }

    private Foreign fromSeason(SeasonExperimentEntity e) {
        boolean done = e.is(SeasonExperimentEntity.STATUS_DONE);
        return new Foreign(e.getId(), SOURCE_SEASON, e.getTitle(), e.getReason() == null ? e.getTitle() : e.getReason(),
            e.getReason() == null ? e.getTitle() : e.getReason(), SEASON_METRICS, done ? "completed" : "running",
            e.getStartDate(), e.endDate(), e.getLengthDays(), done ? seasonVerdict(e.getResult()) : "running",
            e.isKept() ? "keep" : null, null);
    }

    static String seasonVerdict(SeasonExperimentResultJson result) {
        if (result == null || result.verdict() == null) {
            return "inconclusive";
        }
        return switch (result.verdict()) {
            case "insufficient" -> "insufficient_data";
            case "none" -> "no_change";
            default -> {
                boolean anyBetter = result.signalsOrEmpty().stream().anyMatch(s -> s.clear() && Boolean.TRUE.equals(s.better()));
                boolean anyWorse = result.signalsOrEmpty().stream().anyMatch(s -> s.clear() && Boolean.FALSE.equals(s.better()));
                yield anyBetter && !anyWorse ? "supported" : anyWorse && !anyBetter ? "not_supported" : "inconclusive";
            }
        };
    }

    private Foreign fromProactive(ExperimentEntity e) {
        boolean council = ExperimentEntity.SOURCE_COUNCIL.equals(e.getSource());
        boolean done = ExperimentEntity.STATUS_COMPLETED.equals(e.getStatus());
        LocalDate to = e.getStartDate() == null ? null : e.getStartDate().plusDays(e.getTotalDays() - 1L);
        List<String> metrics = proactiveMetrics(e.getMetricKey());
        String verdict = !done ? "running" : council ? councilVerdict(e.getVerdict()) : e.getOutcomeGood() == null ? "inconclusive"
            : e.getOutcomeGood() ? "supported" : "not_supported";
        String decision = e.getDecision() == null ? null : ExperimentEntity.DECISION_KEPT.equals(e.getDecision()) ? "keep" : "drop";
        return new Foreign(e.getId(), council ? SOURCE_COUNCIL : SOURCE_PROACTIVE, e.getTitle(), e.getHypothesis(),
            e.getAskText() != null ? e.getAskText() : e.getHypothesis(), metrics, done ? "completed" : "running",
            e.getStartDate(), to, e.getTotalDays(), verdict, decision, e.getSourcePatternId());
    }

    private static String councilVerdict(String verdict) {
        if (verdict == null) {
            return "inconclusive";
        }
        return switch (verdict) {
            case ExperimentEntity.VERDICT_BETTER -> "supported";
            case ExperimentEntity.VERDICT_WORSE -> "not_supported";
            case ExperimentEntity.VERDICT_SAME -> "no_change";
            case ExperimentEntity.VERDICT_INSUFFICIENT -> "insufficient_data";
            default -> "inconclusive";
        };
    }

    private static List<String> proactiveMetrics(String key) {
        if (key == null) {
            return List.of();
        }
        return switch (key.toLowerCase(Locale.ROOT)) {
            case "weight_trend" -> List.of("weight-delta-kg");
            case "sleep_avg" -> List.of("sleep-duration-h");
            case "training_volume" -> List.of("gym-volume-kg");
            default -> MetricLabels.parse(key).map(k -> List.of(k.wireKey())).orElse(List.of());
        };
    }

    /** The language of the owner (hu or en), for callers that format the catalog's rows. */
    public String languageOf(UUID owner) {
        return language.of(owner);
    }
}
