package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasTwinEdge;
import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinHistoryItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinRelated;
import io.mrkuhne.mezo.api.dto.ExperimentDecisionRequest;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.twin.TwinAction;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDomains;
import io.mrkuhne.mezo.feature.atlas.twin.TwinEvidence;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.feature.proactive.service.ProactiveExperimentService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The N=1 experiments the companion proposed (the council's own experiments live under the expert surface and are not
 * listed). The store lets a decision through only while the experiment is {@code proposed}, so only those advertise one.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class ExperimentSource implements TwinSource {

    public static final String STORE = "experiment";
    private static final List<String> STATUSES = List.of(ExperimentEntity.STATUS_PROPOSED, ExperimentEntity.STATUS_ACTIVE,
        ExperimentEntity.STATUS_COMPLETED, ExperimentEntity.STATUS_DISMISSED);

    private final ExperimentRepository experiments;
    private final ObjectProvider<ProactiveExperimentService> service;

    @Override
    public String kind() {
        return EvidenceRefs.EXPERIMENT;
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        return experiments.findByCreatedByAndStatusInOrderByGeneratedAtDesc(ctx.owner(), STATUSES).stream()
            .filter(e -> !ExperimentEntity.SOURCE_COUNCIL.equals(e.getSource())).map(e -> toItem(ctx, e)).toList();
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        return FactSource.parse(localId).flatMap(id -> experiments.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()))
            .filter(e -> !ExperimentEntity.SOURCE_COUNCIL.equals(e.getSource())).map(e -> toItem(ctx, e));
    }

    static Set<String> domainsOf(String metricKey) {
        if (metricKey == null) {
            return Set.of();
        }
        return switch (metricKey) {
            case PredictionEntity.METRIC_WEIGHT_TREND -> Set.of("body");
            case PredictionEntity.METRIC_SLEEP_AVG -> Set.of("sleep");
            case PredictionEntity.METRIC_TRAINING_VOLUME -> Set.of("training");
            default -> TwinDomains.ofSeries(metricKey.replace('_', '-'));
        };
    }

    TwinItem toItem(TwinContext ctx, ExperimentEntity e) {
        String status = e.getStatus();
        boolean dismissed = ExperimentEntity.STATUS_DISMISSED.equals(status);
        boolean completed = ExperimentEntity.STATUS_COMPLETED.equals(status);
        boolean kept = ExperimentEntity.DECISION_KEPT.equals(e.getDecision());
        boolean dropped = ExperimentEntity.DECISION_DROPPED.equals(e.getDecision());
        String category = dismissed || dropped ? TwinCategory.RETIRED : completed ? (kept ? TwinCategory.CONFIRMED_INSIGHT
            : TwinCategory.STATISTICAL_OBSERVATION) : TwinCategory.HYPOTHESIS;
        String source = dismissed || dropped ? "retired" : kept ? "user_confirmed" : completed ? "statistical" : "model_hypothesis";
        String confirmation = dismissed || dropped ? "rejected"
            : kept || ExperimentEntity.STATUS_ACTIVE.equals(status) ? "confirmed" : "unconfirmed";
        List<String> parts = new ArrayList<>();
        parts.add(e.getHypothesis());
        if (e.getOutcome() != null && !e.getOutcome().isBlank()) {
            parts.add(e.getOutcome());
        }
        if (e.getVerdict() != null) {
            parts.add(ctx.t("Eredmény: ", "Result: ") + e.getVerdict());
        }
        List<AtlasEvidenceRef> refs = new ArrayList<>();
        refs.add(EvidenceRefs.experiment(e.getId(), e.getTitle()));
        if (e.getSourcePatternId() != null) {
            refs.add(EvidenceRefs.pattern(e.getSourcePatternId(), e.getTitle()));
        }
        TwinNodes.Builder b = TwinNodes.node(kind(), e.getId().toString(), category, e.getTitle(), STORE)
            .detail(String.join(" ", parts)).status(status)
            .retiredReason(dismissed ? "dismissed" : dropped ? "dropped" : null)
            .provenance(TwinNodes.provenance(source, STORE + ":" + e.getSource(), e.getGeneratedAt(), e.getDecidedAt(),
                e.getStartDate() == null || !ExperimentEntity.STATUS_ACTIVE.equals(status) ? null
                    : TwinNodes.endOfDay(e.getStartDate().plusDays(e.getTotalDays() - 1L), ctx.zone()), confirmation, null))
            .evidence(refs).updatedAt(e.getDecidedAt()).domains(domainsOf(e.getMetricKey()));
        return (ExperimentEntity.STATUS_PROPOSED.equals(status) && service.getIfAvailable() != null
            ? b.actions(TwinAction.CONFIRM, TwinAction.REJECT) : b).build();
    }

    @Override
    public Optional<TwinItem> act(TwinContext ctx, TwinItem item, TwinAction action, String text) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        ProactiveExperimentService svc = service.getIfAvailable();
        if (svc == null) {
            throw TwinSource.unsupported();
        }
        switch (action) {
            case CONFIRM -> svc.decide(ctx.owner(), id, ExperimentDecisionRequest.builder().decision("accept").build());
            case REJECT -> svc.decide(ctx.owner(), id, ExperimentDecisionRequest.builder().decision("dismiss").build());
            default -> throw TwinSource.unsupported();
        }
        return item(ctx, id.toString());
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        ExperimentEntity e = experiments.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()).orElseThrow(TwinSource::notFound);
        List<AtlasTwinEvidenceItem> evidence = new ArrayList<>();
        if (e.getStartDate() != null) {
            LocalDate end = e.getStartDate().plusDays(e.getTotalDays() - 1L);
            for (MetricKey key : MetricKey.values()) {
                if (key.name().equalsIgnoreCase(e.getMetricKey())) {
                    AtlasEvidenceRef ref = EvidenceRefs.metric(key, e.getStartDate(), end, key.labelHu());
                    evidence.add(AtlasTwinEvidenceItem.builder().id(ref.getId()).kind("metric").label(ref.getLabel())
                        .evidenceRef(ref).build());
                }
            }
        }
        evidence.add(AtlasTwinEvidenceItem.builder().id("experiment:" + id + ":plan").kind("text")
            .label(ctx.t("A terv: ", "The plan: ") + e.getMetricKey() + " " + e.getExpectedDirection() + ", " + e.getTotalDays()
                + ctx.t(" nap", " days")).build());
        List<AtlasTwinHistoryItem> history = new ArrayList<>();
        history.add(TwinEvidence.history(e.getGeneratedAt(), "proposed", ctx.t("Javasolva", "Proposed"), e.getSource()));
        if (e.getDecidedAt() != null) {
            history.add(TwinEvidence.history(e.getDecidedAt(), "decided", ctx.t("Döntés", "Decision"), e.getDecision()));
        }
        List<AtlasTwinRelated> related = new ArrayList<>();
        if (e.getSourcePatternId() != null) {
            related.add(AtlasTwinRelated.builder().id("pattern:" + e.getSourcePatternId()).kind("pattern")
                .label(ctx.t("A megfigyelés, amit tesztel", "The observation it tests")).relation("tests_pattern").build());
        }
        return new TwinDetailParts(evidence, null, history, related);
    }

    @Override
    public List<AtlasTwinEdge> links(TwinContext ctx, Map<String, TwinItem> listed) {
        List<AtlasTwinEdge> edges = new ArrayList<>();
        for (TwinItem item : listed.values()) {
            if (!item.node().getId().startsWith("experiment:")) {
                continue;
            }
            UUID id = UUID.fromString(item.node().getId().substring("experiment:".length()));
            experiments.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()).map(ExperimentEntity::getSourcePatternId)
                .ifPresent(patternId -> {
                    String to = "pattern:" + patternId;
                    if (listed.containsKey(to)) {
                        edges.add(AtlasTwinEdge.builder().id("derived:" + item.node().getId() + ">" + to)
                            .fromId(item.node().getId()).toId(to).kind("tests_pattern").origin("derived").build());
                    }
                });
        }
        return edges;
    }
}
