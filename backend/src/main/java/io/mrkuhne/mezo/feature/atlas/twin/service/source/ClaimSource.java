package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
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
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.ClaimEvidenceEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimFeedbackEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.service.CharacterFeedbackService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The opinions the expert council holds about the owner. An active one counts as an insight (the owner can still
 * disagree); his answer goes through {@link CharacterFeedbackService#apply}: "talál" confirms, "nem igaz" retires it,
 * "pontosítom" records his correction for the next council (the claim's own text is the council's to rewrite).
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class ClaimSource implements TwinSource {

    public static final String STORE = "character_claim";
    private static final String ACTIVE = "ACTIVE";
    private static final String RETIRED = "RETIRED";

    private final CharacterClaimRepository claims;
    private final ObjectProvider<CharacterFeedbackService> feedback;

    @Override
    public String kind() {
        return "claim";
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        List<TwinItem> out = new ArrayList<>();
        for (String status : List.of(ACTIVE, RETIRED)) {
            claims.findByCreatedByAndStatusOrderByConfidenceDesc(ctx.owner(), status).forEach(c -> out.add(toItem(ctx, c)));
        }
        return out;
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        return FactSource.parse(localId).flatMap(id -> claims.findByIdAndCreatedBy(id, ctx.owner())).map(c -> toItem(ctx, c));
    }

    private static String lastKind(CharacterClaimEntity c) {
        ClaimFeedbackEnvelope fb = c.getUserFeedback();
        if (fb == null || fb.events() == null || fb.events().isEmpty()) {
            return null;
        }
        return fb.events().getLast().kind();
    }

    private static List<AtlasEvidenceRef> refs(CharacterClaimEntity c) {
        List<AtlasEvidenceRef> out = new ArrayList<>();
        ClaimEvidenceEnvelope env = c.getEvidence();
        if (env == null || env.refs() == null) {
            return out;
        }
        for (ClaimEvidenceEnvelope.Ref r : env.refs()) {
            try {
                UUID id = UUID.fromString(r.id());
                switch (r.kind() == null ? "" : r.kind()) {
                    case EvidenceRefs.PATTERN -> out.add(EvidenceRefs.pattern(id, r.label()));
                    case EvidenceRefs.FACT -> out.add(EvidenceRefs.fact(id, r.label()));
                    case EvidenceRefs.MEMORY -> out.add(EvidenceRefs.memory(id, r.label()));
                    case EvidenceRefs.EXPERIMENT -> out.add(EvidenceRefs.experiment(id, r.label()));
                    case EvidenceRefs.PERSON -> out.add(EvidenceRefs.person(id, r.label()));
                    default -> { }
                }
            } catch (IllegalArgumentException ignored) {
                // a reference that is not an id of a twin kind is not an evidence ref
            }
        }
        return out;
    }

    TwinItem toItem(TwinContext ctx, CharacterClaimEntity c) {
        boolean active = ACTIVE.equals(c.getStatus());
        String last = lastKind(c);
        String confirmation = !active ? "rejected" : "TALAL".equals(last) ? "confirmed" : "PONTOSITOM".equals(last) ? "corrected" : "unconfirmed";
        List<AtlasEvidenceRef> refs = new ArrayList<>();
        refs.addAll(refs(c));
        TwinNodes.Builder b = TwinNodes.node(kind(), c.getId().toString(), active ? TwinCategory.CONFIRMED_INSIGHT : TwinCategory.RETIRED,
                c.getText(), STORE)
            .detail(ctx.t("Szakértői vélemény (", "Expert opinion (") + c.getProposedBy() + ")")
            .status(c.getStatus().toLowerCase()).retiredReason(active ? null : "retired")
            .provenance(TwinNodes.provenance(active ? "model_hypothesis" : "retired", STORE + ":" + c.getProposedBy(), c.getCreatedAt(),
                c.getUpdatedAt(), TwinNodes.endOfDay(c.getValidTo(), ctx.zone()), confirmation, c.getConfidence()))
            .evidence(refs).updatedAt(c.getUpdatedAt()).domains(Set.of("memory"));
        return (active && feedback.getIfAvailable() != null
            ? b.actions(TwinAction.CONFIRM, TwinAction.REJECT, TwinAction.CORRECT) : b).build();
    }

    @Override
    public Optional<TwinItem> act(TwinContext ctx, TwinItem item, TwinAction action, String text) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        CharacterFeedbackService svc = feedback.getIfAvailable();
        if (svc == null) {
            throw TwinSource.unsupported();
        }
        switch (action) {
            case CONFIRM -> svc.apply(ctx.owner(), id, "TALAL", null);
            case REJECT -> svc.apply(ctx.owner(), id, "NEM_IGAZ", null);
            case CORRECT -> svc.apply(ctx.owner(), id, "PONTOSITOM", FactSource.validText(text));
            default -> throw TwinSource.unsupported();
        }
        return item(ctx, id.toString());
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        CharacterClaimEntity c = claims.findByIdAndCreatedBy(id, ctx.owner()).orElseThrow(TwinSource::notFound);
        List<AtlasTwinEvidenceItem> evidence = new ArrayList<>();
        if (c.getEvidence() != null && c.getEvidence().refs() != null) {
            for (ClaimEvidenceEnvelope.Ref r : c.getEvidence().refs()) {
                evidence.add(AtlasTwinEvidenceItem.builder().id(r.kind() + ":" + r.id()).kind("tag")
                    .label(TwinNodes.cut(r.label() == null ? r.kind() : r.label(), 300)).ref(r.kind() + ":" + r.id()).build());
            }
        }
        List<AtlasTwinHistoryItem> history = new ArrayList<>();
        history.add(TwinEvidence.history(c.getCreatedAt(), "proposed", ctx.t("Megfogalmazva", "Formed"), c.getProposedBy()));
        if (c.getUserFeedback() != null && c.getUserFeedback().events() != null) {
            c.getUserFeedback().events().forEach(e -> history.add(TwinEvidence.history(e.at(), e.kind(),
                ctx.t("A válaszod", "Your answer"), e.text())));
        }
        return new TwinDetailParts(evidence, null, history, List.of());
    }
}
