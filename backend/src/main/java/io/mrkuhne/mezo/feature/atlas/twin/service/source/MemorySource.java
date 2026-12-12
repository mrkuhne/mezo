package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinHistoryItem;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.twin.TwinAction;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinEvidence;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.atlas.twin.config.TwinProperties;
import io.mrkuhne.mezo.feature.atlas.twin.repository.TwinMemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryItemFeedbackService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;

/**
 * Episodic memory (the canonical retrieval projection). Removing one is the store's own suppression
 * ({@link MemoryItemFeedbackService#suppress}) — every chunk of the same source leaves retrieval and the decision is stamped as his.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class MemorySource implements TwinSource {

    public static final String STORE = "memory_item";

    private final TwinMemoryItemRepository heads;
    private final MemoryItemRepository items;
    private final MemoryItemFeedbackService feedback;
    private final TwinProperties properties;

    @Override
    public String kind() {
        return EvidenceRefs.MEMORY;
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        return heads.newestHeads(ctx.owner(), PageRequest.of(0, properties.memoryLimit())).stream().map(i -> toItem(ctx, i)).toList();
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        return FactSource.parse(localId).flatMap(id -> items.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()))
            .map(i -> toItem(ctx, i));
    }

    TwinItem toItem(TwinContext ctx, MemoryItemEntity i) {
        boolean active = MemoryItemEntity.STATE_ACTIVE.equals(i.getState());
        String reason = active ? null : MemoryItemEntity.STATE_SUPPRESSED.equals(i.getState())
            ? (i.getProvenance() != null && i.getProvenance().userSuppressed() ? "user" : "suppressed") : "superseded";
        String text = i.getTitle() != null && !i.getTitle().isBlank() ? i.getTitle() : i.getContent();
        TwinNodes.Builder b = TwinNodes.node(kind(), i.getId().toString(), active ? TwinCategory.STATED_FACT : TwinCategory.RETIRED,
                TwinNodes.cut(text, 200), STORE)
            .detail(TwinNodes.cut(i.getContent(), 500) + " (" + i.getSourceKind() + ", " + i.getOccurredOn() + ")")
            .status(i.getState()).retiredReason(reason)
            .provenance(TwinNodes.provenance(active ? "user_stated" : "retired", STORE + ":" + i.getSourceKind(), i.getCreatedAt(),
                i.getUpdatedAt(), TwinNodes.endOfDay(i.getValidTo(), ctx.zone()), active ? "unconfirmed" : "rejected", null))
            .evidence(List.of(EvidenceRefs.memory(i.getId(), TwinNodes.cut(text, 200)))).updatedAt(i.getUpdatedAt())
            .domains(Set.of("memory"));
        return (active ? b.actions(TwinAction.DELETE) : b).build();
    }

    @Override
    public Optional<TwinItem> act(TwinContext ctx, TwinItem item, TwinAction action, String text) {
        if (action != TwinAction.DELETE) {
            throw TwinSource.unsupported();
        }
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        feedback.suppress(ctx.owner(), id);
        return item(ctx, id.toString());
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        MemoryItemEntity i = items.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()).orElseThrow(TwinSource::notFound);
        Map<String, String> fields = new LinkedHashMap<>();
        fields.put("sourceKind", i.getSourceKind());
        fields.put("occurredOn", String.valueOf(i.getOccurredOn()));
        List<AtlasTwinEvidenceItem> evidence = List.of(AtlasTwinEvidenceItem.builder().id(i.getSourceKind() + ":" + i.getSourceId())
            .kind("record").source(i.getSourceKind()).date(i.getOccurredOn()).quote(TwinNodes.cut(i.getContent(), 500))
            .label(i.getSourceKind() + " " + i.getOccurredOn()).ref(i.getSourceKind() + ":" + i.getSourceId()).fields(fields).build());
        List<AtlasTwinHistoryItem> history = new ArrayList<>();
        history.add(TwinEvidence.history(i.getCreatedAt(), "created", ctx.t("Megjegyezve", "Remembered"), i.getSourceKind()));
        if (!MemoryItemEntity.STATE_ACTIVE.equals(i.getState())) {
            history.add(TwinEvidence.history(i.getUpdatedAt(), i.getState(), ctx.t("Kikerült a használatból", "Taken out of use"),
                item.node().getRetiredReason()));
        }
        return new TwinDetailParts(evidence, null, history, List.of());
    }
}
