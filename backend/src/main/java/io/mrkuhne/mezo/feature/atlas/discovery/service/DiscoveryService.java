package io.mrkuhne.mezo.feature.atlas.discovery.service;

import io.mrkuhne.mezo.api.dto.AtlasDiscovery;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryAlternative;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryConfounder;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryEffect;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryFeedback;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryLinks;
import io.mrkuhne.mezo.api.dto.AtlasDiscoverySignificance;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryVariable;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasPeriod;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.discovery.DiscoveryTexts;
import io.mrkuhne.mezo.feature.atlas.experiment.MetricLabels;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentRepository;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Discoveries 2.0: the read model over the pattern engine's rows. A discovery is listed when its statistics can be
 * recomputed from the owner's data, it is not trivial, not a near-duplicate of a stronger one, and the owner has not
 * waved it away; one that does not survive the multiple-comparison correction is still listed, labelled exploratory.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_DISCOVERY_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class DiscoveryService {

    /** A discovery with the fit it was built from (the detail view needs the points). */
    public record Built(AtlasDiscovery discovery, DiscoveryStatsService.Fit fit) {
    }

    private static final List<String> LEVELS = List.of(UncertaintyRules.LOW, UncertaintyRules.MODERATE, UncertaintyRules.HIGH,
        UncertaintyRules.INSUFFICIENT);

    private final DiscoveryStatsService stats;
    private final DiscoveryFeedbackService feedback;
    private final UncertaintyRules uncertaintyRules;
    private final ObjectProvider<DiscoveryNarrator> narrator;
    private final AtlasEventService events;
    private final AtlasExperimentRepository experiments;
    private final GraphNodeRepository graphNodes;
    private final OwnerToday ownerToday;
    private final AtlasLanguage language;
    private final io.mrkuhne.mezo.feature.atlas.core.config.AtlasProperties atlasProperties;

    /** The listable discoveries, strongest and most certain first; also records {@code discovery_new} for the ones shown. */
    @Transactional
    public List<AtlasDiscovery> list(UUID owner, String status, int limit) {
        String lang = language.of(owner);
        List<AtlasDiscovery> out = new ArrayList<>();
        for (DiscoveryStatsService.Fit fit : listableFits(owner)) {
            AtlasDiscovery d = build(owner, fit, lang, feedback.state(owner, fit.pattern().getId()), false);
            if (status != null && !status.equals(d.getStatus())) {
                continue;
            }
            out.add(d);
            if (out.size() >= limit) {
                break;
            }
        }
        out.forEach(d -> recordNew(owner, d));
        return out;
    }

    /** One listable discovery; a foreign, forgotten, hidden or no longer computable one is a 404. */
    @Transactional(readOnly = true)
    public Built get(UUID owner, UUID id, boolean mayReword) {
        String lang = language.of(owner);
        return listableFits(owner).stream().filter(f -> f.pattern().getId().equals(id)).findFirst()
            .map(f -> new Built(build(owner, f, lang, feedback.state(owner, id), mayReword), f))
            .orElseThrow(DiscoveryService::notFound);
    }

    /** The discovery after a verdict: also when the verdict just hid it (the card the owner tapped must still answer). */
    @Transactional(readOnly = true)
    public AtlasDiscovery afterFeedback(UUID owner, UUID id) {
        String lang = language.of(owner);
        DiscoveryStatsService.Fit fit = stats.fitAll(owner, java.util.Set.of(PatternEntity.STATUS_PROPOSED, PatternEntity.STATUS_MONITORING,
                PatternEntity.STATUS_CONFIRMED, PatternEntity.STATUS_REJECTED, PatternEntity.STATUS_REFUTED))
            .stream().filter(f -> f.pattern().getId().equals(id)).findFirst()
            .orElseThrow(DiscoveryService::notFound);
        return build(owner, fit, lang, feedback.state(owner, id), false);
    }

    /** The fits that pass every listing filter, strongest first. */
    @Transactional(readOnly = true)
    public List<DiscoveryStatsService.Fit> listableFits(UUID owner) {
        List<DiscoveryStatsService.Fit> fits = new ArrayList<>(stats.fitAll(owner));
        fits.removeIf(f -> feedback.hidden(feedback.state(owner, f.pattern().getId())));
        fits.sort(Comparator.comparing(DiscoveryStatsService.Fit::survives).reversed()
            .thenComparing((DiscoveryStatsService.Fit f) -> Math.abs(f.effect()), Comparator.reverseOrder())
            .thenComparing(DiscoveryStatsService.Fit::n, Comparator.reverseOrder()));
        Set<String> seen = new HashSet<>();
        List<DiscoveryStatsService.Fit> out = new ArrayList<>();
        for (DiscoveryStatsService.Fit f : fits) {
            String a = f.x().wireKey();
            String b = f.y().wireKey();
            String key = a.compareTo(b) <= 0 ? a + "|" + b : b + "|" + a;
            if (seen.add(key)) { // a near-identical discovery (same pair, either order, same window) is already listed
                out.add(f);
            }
        }
        return out;
    }

    /** The fact sheet a model may reword from: every number in it was computed. */
    static String factSheet(AtlasDiscovery d, String lang) {
        boolean en = "en".equals(lang);
        Locale locale = en ? Locale.ENGLISH : Locale.forLanguageTag("hu");
        AtlasDiscoveryEffect e = d.getEffect();
        StringBuilder sb = new StringBuilder(en ? "Facts:\n" : "Tények:\n");
        sb.append(en ? "- first variable: " : "- első változó: ").append(d.getVariables().get(0).getLabel()).append('\n');
        sb.append(en ? "- second variable: " : "- második változó: ").append(d.getVariables().get(1).getLabel()).append('\n');
        sb.append(en ? "- direction: " : "- irány: ").append(d.getDirection()).append('\n');
        sb.append(en ? "- strength: " : "- erősség: ").append(DiscoveryTexts.strengthWord(e.getMagnitude(), lang)).append('\n');
        sb.append("- ").append("cliffs_delta".equals(e.getMeasure()) ? "delta" : "r").append(" = ")
            .append(String.format(locale, "%.2f", e.getValue().doubleValue())).append('\n');
        sb.append(en ? "- days: " : "- napok: ").append(d.getSampleSize()).append('\n');
        if (d.getLagDays() != null && d.getLagDays() > 0) {
            sb.append(en ? "- the second is read days later: " : "- a másodikat ennyi nappal később olvassuk: ").append(d.getLagDays()).append('\n');
        }
        if (e.getIntervalLow() != null && e.getIntervalHigh() != null) {
            sb.append(en ? "- 95 % interval: " : "- 95 %-os sáv: ").append(String.format(locale, "%.2f", e.getIntervalLow().doubleValue()))
                .append(" - ").append(String.format(locale, "%.2f", e.getIntervalHigh().doubleValue())).append('\n');
        }
        return sb.toString();
    }

    AtlasDiscovery build(UUID owner, DiscoveryStatsService.Fit fit, String lang, DiscoveryFeedbackService.State state,
                         boolean mayReword) {
        PatternEntity pattern = fit.pattern();
        List<DiscoveryStatsService.Confounder> confounders = stats.confounders(owner, fit, lang);
        boolean confounded = confounders.stream().anyMatch(DiscoveryStatsService.Confounder::weakens);
        List<String> extra = new ArrayList<>();
        if (!fit.survives()) {
            extra.add(fit.n() < atlasProperties.uncertainty().solidSample() ? UncertaintyRules.SMALL_SAMPLE : "noisy_signal");
        }
        if (confounded) {
            extra.add("confounded");
        }
        if (selfReported(fit.x()) || selfReported(fit.y())) {
            extra.add("self_reported");
        }
        boolean recent = stats.recentChange(fit);
        if (recent) {
            extra.add("recent_change");
        }
        AtlasUncertainty base = uncertaintyRules.of(fit.n(), fit.coverage(), extra.toArray(String[]::new));
        String level = base.getLevel();
        if (!fit.survives()) {
            level = atLeast(level, UncertaintyRules.HIGH);
        }
        if (confounded) {
            level = atLeast(level, UncertaintyRules.MODERATE);
        }
        base.setLevel(level);
        base.setNote(DiscoveryTexts.uncertaintyNote(fit.survives(), confounded, fit.n(), lang));

        String xLabel = MetricLabels.of(fit.x(), lang);
        String yLabel = MetricLabels.of(fit.y(), lang);
        AtlasDiscoveryEffect effect = AtlasDiscoveryEffect.builder()
            .measure(fit.measure()).value(dec(fit.effect(), 3)).magnitude(fit.magnitude())
            .intervalLow(fit.low() == null ? null : dec(fit.low(), 3)).intervalHigh(fit.high() == null ? null : dec(fit.high(), 3))
            .intervalLevel(fit.low() == null ? null : dec(0.95, 2)).build();
        AtlasDiscovery draft = AtlasDiscovery.builder()
            .id(pattern.getId()).patternId(pattern.getId())
            .status(statusOf(pattern.getStatus()))
            .title(cut(pattern.getTitle(), 200))
            .statement("")
            .variables(new ArrayList<>(List.of(
                AtlasDiscoveryVariable.builder().metric(fit.x().wireKey()).label(xLabel).role("x").build(),
                AtlasDiscoveryVariable.builder().metric(fit.y().wireKey()).label(yLabel).role("y").build())))
            .lagDays(fit.lag())
            .period(AtlasPeriod.builder().from(fit.from()).to(fit.to()).build())
            .sampleSize(fit.n())
            .coverage(dec(fit.coverage(), 2))
            .direction(fit.direction())
            .effect(effect)
            .significance(AtlasDiscoverySignificance.builder().pValue(dec(fit.p(), 4))
                .testedTogether(Math.max(1, fit.testedTogether())).survivesCorrection(fit.survives()).build())
            .uncertainty(base)
            .confounders(new ArrayList<>(confounders.stream().map(c -> AtlasDiscoveryConfounder.builder()
                .metric(c.token()).label(cut(c.label(), 80)).partialValue(dec(c.partial(), 3)).weakens(c.weakens())
                .note(cut(c.note(), 240)).build()).toList()))
            .alternativeExplanations(new ArrayList<>(alternatives(fit, confounders, recent, lang)))
            .feedback(AtlasDiscoveryFeedback.builder().state(state.verdict()).reasons(new ArrayList<>(state.notes())).build())
            .evidenceRefs(new ArrayList<>(evidence(fit, lang)))
            .links(links(owner, pattern.getId()))
            .updatedAt(OffsetDateTime.ofInstant(latest(pattern.getLastDetectedAt(), state.at()), ZoneOffset.UTC))
            .build();
        String template = cut(DiscoveryTexts.statement(xLabel, yLabel, fit.direction(), fit.magnitude(), fit.lag(), fit.measure(),
            fit.effect(), fit.n(), lang), 400);
        String statement = template;
        DiscoveryNarrator wording = narrator.getIfAvailable();
        if (wording != null) {
            statement = wording.reword(owner, pattern.getId(), lang, factSheet(draft, lang), mayReword).orElse(template);
        }
        draft.setStatement(statement);
        return draft;
    }

    private List<AtlasDiscoveryAlternative> alternatives(DiscoveryStatsService.Fit fit,
                                                         List<DiscoveryStatsService.Confounder> confounders, boolean recent,
                                                         String lang) {
        List<String> codes = new ArrayList<>();
        if (fit.lag() == 0) {
            codes.add("reverse_direction");
        }
        boolean loadWeakens = confounders.stream().anyMatch(c -> c.weakens() && (c.token().contains("load")
            || c.token().equals("recovery_days")));
        if (loadWeakens || fit.x().domain() == io.mrkuhne.mezo.feature.companion.service.MetricDomain.TRAIN
            || fit.y().domain() == io.mrkuhne.mezo.feature.companion.service.MetricDomain.TRAIN) {
            codes.add("shared_cause_workload");
        }
        if (confounders.stream().anyMatch(c -> c.weakens() && c.token().equals("weekend"))) {
            codes.add("weekday_effect");
        }
        if (selfReported(fit.x()) || selfReported(fit.y())) {
            codes.add("self_report_bias");
        }
        if (fit.coverage() < atlasProperties.uncertainty().solidCoverage()) {
            codes.add("measurement_gap");
        }
        if (fit.n() < atlasProperties.uncertainty().solidSample()) {
            codes.add("small_sample");
        }
        if (recent) {
            codes.add("recent_change");
        }
        if (codes.isEmpty()) {
            codes.add("shared_cause_workload"); // an unmeasured common cause is always possible
        }
        return codes.stream().map(c -> AtlasDiscoveryAlternative.builder().code(c).text(DiscoveryTexts.alternative(c, lang)).build())
            .toList();
    }

    private static boolean selfReported(MetricKey key) {
        String name = key.name();
        return name.startsWith("CHECKIN_") || name.startsWith("TEXT_") || key == MetricKey.SLEEP_QUALITY
            || key == MetricKey.MEAL_SCORE || key == MetricKey.GYM_WORKLOAD || key == MetricKey.GYM_JOINT_PAIN
            || key == MetricKey.TRAINING_RPE || key == MetricKey.HABITS_DONE;
    }

    private List<AtlasEvidenceRef> evidence(DiscoveryStatsService.Fit fit, String lang) {
        List<AtlasEvidenceRef> refs = new ArrayList<>();
        refs.add(EvidenceRefs.pattern(fit.pattern().getId(), cut(fit.pattern().getTitle(), 200)));
        refs.add(EvidenceRefs.metric(fit.x(), fit.from(), fit.to(), MetricLabels.of(fit.x(), lang)));
        refs.add(EvidenceRefs.metric(fit.y(), fit.from().plusDays(fit.lag()), fit.to().plusDays(fit.lag()), MetricLabels.of(fit.y(), lang)));
        return refs;
    }

    private AtlasDiscoveryLinks links(UUID owner, UUID patternId) {
        UUID node = graphNodes.findByCreatedByAndSourceKindAndSourceIdAndDeletedFalse(owner, "pattern", patternId)
            .map(n -> n.getId()).orElse(null);
        UUID experiment = experiments.findByCreatedByAndSourcePatternIdAndDeletedFalseOrderByStartDateDesc(owner, patternId)
            .stream().findFirst().map(AtlasExperimentEntity::getId).orElse(null);
        return AtlasDiscoveryLinks.builder().twinNodeId(node).experimentId(experiment).build();
    }

    private void recordNew(UUID owner, AtlasDiscovery d) {
        events.record(owner, AtlasEventService.DISCOVERY_NEW, "discovery", d.getId(), ownerToday.now(),
            Map.of("survivesCorrection", d.getSignificance().getSurvivesCorrection()), "discovery:" + d.getPatternId());
    }

    private static String statusOf(String patternStatus) {
        return switch (patternStatus) {
            case PatternEntity.STATUS_MONITORING -> "watching";
            case PatternEntity.STATUS_CONFIRMED -> "confirmed";
            default -> "new";
        };
    }

    private static String atLeast(String level, String floor) {
        return LEVELS.indexOf(level) >= LEVELS.indexOf(floor) ? level : floor;
    }

    private static Instant latest(Instant a, Instant b) {
        return b != null && b.isAfter(a) ? b : a;
    }

    private static BigDecimal dec(double v, int scale) {
        return BigDecimal.valueOf(v).setScale(scale, RoundingMode.HALF_UP);
    }

    private static String cut(String s, int max) {
        return s == null ? "" : s.length() <= max ? s : s.substring(0, max - 1) + "…";
    }

    private static SystemRuntimeErrorException notFound() {
        return new SystemRuntimeErrorException(SystemMessage.error("ATLAS_DISCOVERY_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
    }

    /** Used by the resolver: the discovery, or empty when it is not (or no longer) listable. */
    public Optional<Built> find(UUID owner, UUID id) {
        try {
            return Optional.of(get(owner, id, false));
        } catch (SystemRuntimeErrorException e) {
            return Optional.empty();
        }
    }
}
