package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinEvidence;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.capacity.entity.CapacityPatternEntity;
import io.mrkuhne.mezo.feature.capacity.repository.CapacityPatternRepository;
import io.mrkuhne.mezo.feature.capacity.service.CapacityPatterns;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Recurring shapes of the owner's days that the day-capacity job learned (computed by code from his calendar, sleep and
 * sessions). Only a pattern the job itself would show ({@link CapacityPatterns#visible}) is listed. The store keeps no
 * owner action for it, so none is offered.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class CapacitySource implements TwinSource {

    public static final String STORE = "capacity_pattern";

    private final CapacityPatternRepository patterns;
    private final UncertaintyRules uncertaintyRules;

    @Override
    public String kind() {
        return "capacity";
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        return patterns.findByCreatedByAndDeletedFalse(ctx.owner()).stream().filter(CapacitySource::shown)
            .map(p -> toItem(ctx, p)).toList();
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        return FactSource.parse(localId).flatMap(id -> patterns.findById(id))
            .filter(p -> ctx.owner().equals(p.getCreatedBy()) && !p.isDeleted()).filter(CapacitySource::shown).map(p -> toItem(ctx, p));
    }

    private static boolean shown(CapacityPatternEntity p) {
        return CapacityPatterns.visible(p.getEvidence(), p.getConsistent())
            && (p.getPayload() == null || !Boolean.FALSE.equals(p.getPayload().get("contrast")));
    }

    private static String text(CapacityPatternEntity p, String key, String fallback) {
        Object v = p.getPayload() == null ? null : p.getPayload().get(key);
        return v instanceof String s && !s.isBlank() ? s : fallback;
    }

    TwinItem toItem(TwinContext ctx, CapacityPatternEntity p) {
        return TwinNodes.node(kind(), p.getId().toString(), TwinCategory.COMPUTED, text(p, "title", p.getKey()), STORE)
            .detail(text(p, "body", p.getKey()) + " (" + p.getConsistent() + "/" + p.getEvidence() + ")")
            .provenance(TwinNodes.provenance("computed", STORE + ":" + p.getKey(), p.getCreatedAt(), p.getUpdatedAt(), null, "unconfirmed", null))
            .uncertainty(TwinNodes.withoutCoverage(uncertaintyRules.of(p.getEvidence(), 1.0)))
            .updatedAt(p.getUpdatedAt()).domains(Set.of("recovery")).build();
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        String local = item.node().getId().substring("capacity:".length());
        CapacityPatternEntity p = FactSource.parse(local).flatMap(patterns::findById)
            .filter(x -> ctx.owner().equals(x.getCreatedBy())).orElseThrow(TwinSource::notFound);
        Map<String, String> numbers = new LinkedHashMap<>();
        numbers.put("occurrences", String.valueOf(p.getEvidence()));
        numbers.put("consistent", String.valueOf(p.getConsistent()));
        if (p.getLastSeen() != null) {
            numbers.put("lastSeen", p.getLastSeen().toString());
        }
        AtlasTwinEvidenceItem stat = TwinEvidence.statistic("capacity:" + local + ":counts",
            ctx.t("Hányszor fordult elő", "How often it occurred"), numbers);
        return new TwinDetailParts(List.of(stat), null, List.of(), List.of());
    }
}
