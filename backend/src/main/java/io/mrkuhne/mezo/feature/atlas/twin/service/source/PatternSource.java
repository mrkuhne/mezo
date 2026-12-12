package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasTwinEdge;
import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinHistoryItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinRelated;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.api.dto.PatternDecisionRequest;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.twin.TwinAction;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDomains;
import io.mrkuhne.mezo.feature.atlas.twin.TwinEvidence;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.reflection.service.ObservationFeedService;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.PatternService;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.LinkedHashMap;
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
 * The pattern store: statistical observations (the nightly correlation job), hypotheses (self-proposed, falsifiable),
 * confirmed insights and every retired state. A forgotten pattern is hidden for good. Decisions go through
 * {@link PatternService#decide}, forgetting through {@link ForgetService#forgetObservation}.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class PatternSource implements TwinSource {

    public static final String STORE = "pattern";
    private static final Set<String> RETIRED = Set.of(PatternEntity.STATUS_REJECTED, PatternEntity.STATUS_REFUTED,
        PatternEntity.STATUS_DORMANT, PatternEntity.STATUS_TRIVIAL);
    /** Events that are numbers or chatter, not status changes. */
    private static final Set<String> NOT_HISTORY = Set.of(PatternEventEntity.KIND_SNAPSHOT, PatternEventEntity.KIND_EVIDENCE,
        PatternEventEntity.KIND_OBSERVATION);

    private final PatternRepository patterns;
    private final PatternEventRepository events;
    private final PatternService patternService;
    private final ForgetService forget;
    private final ExperimentRepository experiments;
    private final UncertaintyRules uncertaintyRules;
    private final ObjectProvider<ObservationFeedService> feed;

    @Override
    public String kind() {
        return EvidenceRefs.PATTERN;
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        return patterns.findByCreatedByAndDeletedFalseOrderByLastDetectedAtDesc(ctx.owner()).stream()
            .filter(p -> !p.isForgotten()).map(p -> toItem(ctx, p)).toList();
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        return FactSource.parse(localId).flatMap(id -> patterns.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()))
            .filter(p -> !p.isForgotten()).map(p -> toItem(ctx, p));
    }

    TwinItem toItem(TwinContext ctx, PatternEntity p) {
        boolean statistical = PatternEntity.KIND_STATISTICAL.equals(p.getKind());
        boolean confirmed = PatternEntity.STATUS_CONFIRMED.equals(p.getStatus());
        boolean retired = RETIRED.contains(p.getStatus());
        String category = confirmed ? TwinCategory.CONFIRMED_INSIGHT : retired ? TwinCategory.RETIRED
            : statistical ? TwinCategory.STATISTICAL_OBSERVATION : TwinCategory.HYPOTHESIS;
        String source = confirmed ? "user_confirmed" : retired ? "retired" : statistical ? "statistical" : "model_hypothesis";
        String confirmation = confirmed ? "confirmed" : PatternEntity.STATUS_REJECTED.equals(p.getStatus()) ? "rejected" : "unconfirmed";
        var updated = TwinNodes.latest(p.getLastDetectedAt(), p.getRecheckedAt());
        List<AtlasEvidenceRef> refs = new ArrayList<>();
        refs.add(EvidenceRefs.pattern(p.getId(), p.getTitle()));
        if (p.getPromotedFactId() != null) {
            refs.add(EvidenceRefs.fact(p.getPromotedFactId(), p.getTitle()));
        }
        TwinNodes.Builder b = TwinNodes.node(kind(), p.getId().toString(), category, p.getTitle(), STORE)
            .detail(detail(ctx, p)).status(p.getStatus()).retiredReason(retired ? p.getStatus() : null)
            .provenance(TwinNodes.provenance(source, STORE + ":" + (p.getOrigin() == null ? p.getKind() : p.getOrigin()),
                p.getCreatedAt(), updated, null, confirmation, p.getConfidence()))
            .uncertainty(uncertainty(p)).evidence(refs).updatedAt(updated)
            .domains(TwinDomains.ofSeries(p.getPairKey(),
                p.getTestPlan() == null ? null : p.getTestPlan().seriesA(), p.getTestPlan() == null ? null : p.getTestPlan().seriesB()));
        boolean ownedByReflection = p.isReflectionOwned();
        List<TwinAction> actions = new ArrayList<>();
        switch (p.getStatus()) {
            case PatternEntity.STATUS_CONFIRMED -> actions.add(TwinAction.REJECT);
            case PatternEntity.STATUS_REJECTED, PatternEntity.STATUS_REFUTED -> actions.add(TwinAction.CONFIRM);
            case PatternEntity.STATUS_TRIVIAL -> { }
            default -> {
                actions.add(TwinAction.CONFIRM);
                actions.add(TwinAction.REJECT);
            }
        }
        if (ownedByReflection) {
            actions.add(TwinAction.DELETE);
        }
        return b.actions(actions.toArray(TwinAction[]::new)).build();
    }

    private String detail(TwinContext ctx, PatternEntity p) {
        List<String> parts = new ArrayList<>();
        if (p.getMechanism() != null && !p.getMechanism().isBlank()) {
            parts.add(TwinNodes.cut(p.getMechanism(), 500));
        }
        List<String> numbers = new ArrayList<>();
        if (p.getR() != null) {
            numbers.add("r = " + p.getR().setScale(2, RoundingMode.HALF_UP).toPlainString());
        }
        if (p.getN() != null) {
            numbers.add("n = " + p.getN());
        }
        if (p.getP() != null) {
            numbers.add("p = " + p.getP().setScale(3, RoundingMode.HALF_UP).toPlainString());
        }
        if (!numbers.isEmpty()) {
            parts.add(String.join(" · ", numbers) + ctx.t(" (összefüggés, nem ok-okozat)", " (an association, not a cause)"));
        }
        int checks = p.getEvidenceHits() + p.getEvidenceMisses();
        if (checks > 0) {
            parts.add(ctx.t(p.getEvidenceHits() + " az " + checks + " ellenőrzésből egyezett",
                p.getEvidenceHits() + " of " + checks + " checks agreed"));
        }
        if (p.getBelief() != null) {
            parts.add(ctx.t("Bizonyosság (kód számolja): ", "Belief (computed by code): ")
                + p.getBelief().setScale(2, RoundingMode.HALF_UP).toPlainString());
        }
        return String.join(" ", parts);
    }

    private AtlasUncertainty uncertainty(PatternEntity p) {
        int sample = p.getN() != null ? p.getN() : p.getEvidenceHits() + p.getEvidenceMisses();
        if (p.getN() == null && sample == 0) {
            return null;
        }
        return TwinNodes.withoutCoverage(uncertaintyRules.of(sample, 1.0));
    }

    @Override
    public Optional<TwinItem> act(TwinContext ctx, TwinItem item, TwinAction action, String text) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        switch (action) {
            case CONFIRM -> patternService.decide(ctx.owner(), id, PatternDecisionRequest.builder().decision("confirm").build());
            case REJECT -> patternService.decide(ctx.owner(), id, PatternDecisionRequest.builder().decision("reject").build());
            case DELETE -> forget.forgetObservation(ctx.owner(), id);
            default -> throw TwinSource.unsupported();
        }
        return item(ctx, id.toString());
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        PatternEntity p = patterns.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()).orElseThrow(TwinSource::notFound);
        List<AtlasTwinEvidenceItem> evidence = new ArrayList<>();
        if (p.getR() != null || p.getN() != null || p.getP() != null) {
            Map<String, String> numbers = new LinkedHashMap<>();
            if (p.getR() != null) {
                numbers.put("r", p.getR().toPlainString());
            }
            if (p.getN() != null) {
                numbers.put("n", p.getN().toString());
            }
            if (p.getP() != null) {
                numbers.put("p", p.getP().toPlainString());
            }
            evidence.add(TwinEvidence.statistic("pattern:" + id + ":statistic",
                ctx.t("A tárolt statisztika", "The stored statistic"), numbers));
        }
        ObservationFeedService observationFeed = feed.getIfAvailable();
        if (observationFeed != null) {
            evidence.addAll(TwinEvidence.fromObservation(observationFeed.rowEvidence(ctx.owner(), p)));
        }
        List<AtlasTwinHistoryItem> history = new ArrayList<>();
        for (PatternEventEntity e : events.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(ctx.owner(), id)) {
            if (NOT_HISTORY.contains(e.getKind())) {
                continue;
            }
            var payload = e.getPayload();
            String detail = payload == null ? null : payload.choice() != null ? payload.choice()
                : payload.confirmSource() != null ? payload.confirmSource() : null;
            history.add(TwinEvidence.history(e.getOccurredAt(), e.getKind(), e.getKind(), detail));
        }
        List<AtlasTwinRelated> related = new ArrayList<>();
        if (p.getPromotedFactId() != null) {
            related.add(AtlasTwinRelated.builder().id("fact:" + p.getPromotedFactId()).kind("fact")
                .label(ctx.t("A belőle lett tény", "The fact it became")).relation("promoted_to").build());
        }
        for (ExperimentEntity e : experiments.findByCreatedByAndSourcePatternIdAndDeletedFalse(ctx.owner(), id)) {
            related.add(AtlasTwinRelated.builder().id("experiment:" + e.getId()).kind("experiment")
                .label(TwinNodes.cut(e.getTitle(), 300)).relation("tested_by").build());
        }
        return new TwinDetailParts(evidence, null, history, related);
    }

    @Override
    public List<AtlasTwinEdge> links(TwinContext ctx, Map<String, TwinItem> listed) {
        List<AtlasTwinEdge> edges = new ArrayList<>();
        for (PatternEntity p : patterns.findByCreatedByAndPromotedFactIdIsNotNullAndDeletedFalse(ctx.owner())) {
            String from = "pattern:" + p.getId();
            String to = "fact:" + p.getPromotedFactId();
            if (listed.containsKey(from) && listed.containsKey(to)) {
                edges.add(AtlasTwinEdge.builder().id("derived:" + from + ">" + to).fromId(from).toId(to)
                    .kind("promoted_to").origin("derived").build());
            }
        }
        return edges;
    }
}
