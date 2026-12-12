package io.mrkuhne.mezo.feature.atlas.experiment.service;

import io.mrkuhne.mezo.api.dto.AtlasExperimentBaselinePreview;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraft;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraftRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentMetric;
import io.mrkuhne.mezo.api.dto.AtlasExperimentOverlap;
import io.mrkuhne.mezo.api.dto.AtlasExperimentReason;
import io.mrkuhne.mezo.api.dto.AtlasExperimentSafety;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.experiment.MetricLabels;
import io.mrkuhne.mezo.feature.atlas.experiment.config.ExperimentProperties;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * Validates an experiment draft and answers with its safety screen, overlaps and a baseline preview. Creates nothing:
 * the same code runs again when the owner starts it, so a draft that was safe a minute ago is screened again.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_EXPERIMENT_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class ExperimentDraftService {

    /** The longest plan or baseline the contract accepts. */
    public static final int CONTRACT_MAX_DAYS = 90;

    /** The owner's draft in plain values (from a request, a template or the parsed text). */
    public record DraftSpec(String title, String hypothesis, String goal, String protocol, List<MetricInput> metrics,
                            String expectedDirection, int plannedDays, Integer baselineDays, UUID sourceDiscoveryId,
                            boolean acknowledgeOverlap) {
    }

    /** One watched metric of a draft. */
    public record MetricInput(String metric, boolean primary) {
    }

    /** A validated draft with the resolved internals the start needs. */
    public record Prepared(AtlasExperimentDraft draft, List<MetricKey> metrics, MetricKey primary, boolean acknowledgeOverlap) {
    }

    private final ExperimentProperties properties;
    private final ExperimentSafetyScreen safetyScreen;
    private final ExperimentSeriesReader series;
    private final ExperimentCatalogService catalog;
    private final PatternRepository patternRepository;
    private final OwnerToday ownerToday;
    private final AtlasLanguage language;

    public static DraftSpec specOf(AtlasExperimentDraftRequest request) {
        List<MetricInput> metrics = request.getMetrics().stream()
            .map(m -> new MetricInput(m.getMetric(), Boolean.TRUE.equals(m.getPrimary()))).toList();
        return new DraftSpec(request.getTitle(), request.getHypothesis(), request.getGoal(), request.getProtocol(), metrics,
            request.getExpectedDirection(), request.getPlannedDays(), request.getBaselineDays(),
            request.getSourceDiscoveryId(), Boolean.TRUE.equals(request.getAcknowledgeOverlap()));
    }

    /** Validate and screen; throws 400 for malformed input and 404 for a foreign source discovery, otherwise answers. */
    public Prepared prepare(UUID owner, DraftSpec spec) {
        String lang = language.of(owner);
        Map<MetricKey, Boolean> metrics = resolveMetrics(owner, spec);
        MetricKey primary = metrics.entrySet().stream().filter(Map.Entry::getValue).map(Map.Entry::getKey).findFirst()
            .orElseGet(() -> metrics.keySet().iterator().next());
        if (spec.plannedDays() < properties.minDays() || spec.plannedDays() > CONTRACT_MAX_DAYS) {
            throw invalid("plannedDays");
        }
        int baselineDays = spec.baselineDays() == null ? spec.plannedDays() : spec.baselineDays();
        if (baselineDays < 1 || baselineDays > CONTRACT_MAX_DAYS) {
            throw invalid("baselineDays");
        }
        if (!"up".equals(spec.expectedDirection()) && !"down".equals(spec.expectedDirection())) {
            throw invalid("expectedDirection");
        }
        if (spec.sourceDiscoveryId() != null
            && patternRepository.findByIdAndCreatedByAndDeletedFalse(spec.sourceDiscoveryId(), owner).isEmpty()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_DISCOVERY_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
        }

        LocalDate start = ownerToday.today();
        ExperimentSafetyScreen.Result screen = safetyScreen.screen(owner, lang,
            java.util.Arrays.asList(spec.title(), spec.hypothesis(), spec.goal(), spec.protocol()),
            new ArrayList<>(metrics.keySet()), primary, spec.expectedDirection(), spec.plannedDays(), start);

        List<String> wireKeys = metrics.keySet().stream().map(MetricKey::wireKey).toList();
        List<AtlasExperimentOverlap> overlaps = catalog.runningSharing(owner, wireKeys, null);

        LocalDate baselineFrom = start.minusDays(baselineDays);
        LocalDate baselineTo = start.minusDays(1);
        List<AtlasExperimentBaselinePreview> preview = new ArrayList<>();
        List<AtlasExperimentReason> warnings = new ArrayList<>();
        for (MetricKey metric : metrics.keySet()) {
            int n = series.series(owner, metric, baselineFrom, baselineTo).size();
            preview.add(AtlasExperimentBaselinePreview.builder().metric(metric.wireKey()).label(MetricLabels.of(metric, lang))
                .n(n).coverage(BigDecimal.valueOf((double) n / baselineDays).setScale(2, RoundingMode.HALF_UP)).build());
            if (n == 0) {
                warnings.add(reason("no_baseline_data", lang, metric, lang));
            } else if (n < properties.minSideDays()) {
                warnings.add(reason("thin_baseline", lang, metric, lang));
            }
        }
        if (spec.plannedDays() < properties.minSideDays()) {
            warnings.add(AtlasExperimentReason.builder().code("small_window").text(ExperimentTexts.warning("small_window", lang)).build());
        }

        List<AtlasExperimentMetric> metricDtos = metrics.entrySet().stream().map(e -> AtlasExperimentMetric.builder()
            .metric(e.getKey().wireKey()).label(MetricLabels.of(e.getKey(), lang)).primary(e.getKey() == primary).build()).toList();
        AtlasExperimentDraft draft = AtlasExperimentDraft.builder()
            .title(title(spec))
            .hypothesis(spec.hypothesis().strip())
            .goal(blankToNull(spec.goal()))
            .protocol(spec.protocol().strip())
            .metrics(new ArrayList<>(metricDtos))
            .expectedDirection(spec.expectedDirection())
            .plannedDays(spec.plannedDays())
            .baselineDays(baselineDays)
            .sourceDiscoveryId(spec.sourceDiscoveryId())
            .safety(AtlasExperimentSafety.builder().allowed(screen.allowed())
                .reasons(new ArrayList<>(screen.reasons().stream().map(r ->
                    AtlasExperimentReason.builder().code(r.code()).text(r.text()).build()).toList()))
                .safeAlternative(screen.safeAlternative()).build())
            .overlapsWith(new ArrayList<>(overlaps))
            .baselinePreview(preview)
            .warnings(warnings)
            .build();
        return new Prepared(draft, List.copyOf(metrics.keySet()), primary, spec.acknowledgeOverlap());
    }

    private static AtlasExperimentReason reason(String code, String lang, MetricKey metric, String language) {
        return AtlasExperimentReason.builder().code(code)
            .text(MetricLabels.of(metric, language) + ": " + ExperimentTexts.warning(code, lang)).build();
    }

    private Map<MetricKey, Boolean> resolveMetrics(UUID owner, DraftSpec spec) {
        if (spec.metrics() == null || spec.metrics().isEmpty() || spec.metrics().size() > 4) {
            throw invalid("metrics");
        }
        if (spec.hypothesis() == null || spec.hypothesis().isBlank() || spec.protocol() == null || spec.protocol().isBlank()) {
            throw invalid(spec.hypothesis() == null || spec.hypothesis().isBlank() ? "hypothesis" : "protocol");
        }
        Map<MetricKey, Boolean> out = new LinkedHashMap<>();
        boolean anyPrimary = false;
        for (MetricInput input : spec.metrics()) {
            MetricKey key = MetricLabels.parse(input.metric()).orElseThrow(() -> invalid("metrics"));
            if (!key.correlatable() && key != MetricKey.WEEKEND) {
                throw invalid("metrics");
            }
            if (!series.allowed(owner, key)) {
                throw invalid("metrics");
            }
            boolean primary = input.primary() && !anyPrimary;
            anyPrimary |= primary;
            out.merge(key, primary, (a, b) -> a || b);
        }
        return out;
    }

    private static String title(DraftSpec spec) {
        String given = blankToNull(spec.title());
        String base = given != null ? given : spec.hypothesis().strip();
        return base.length() <= 120 ? base : base.substring(0, 117) + "...";
    }

    private static String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s.strip();
    }

    private static SystemRuntimeErrorException invalid(String field) {
        return new SystemRuntimeErrorException(SystemMessage.field("VALIDATION_INVALID_VALUE", field).build(), HttpStatus.BAD_REQUEST);
    }
}
