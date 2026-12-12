package io.mrkuhne.mezo.feature.atlas.twin.service;

import io.mrkuhne.mezo.api.dto.AtlasTwinEdge;
import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import io.mrkuhne.mezo.api.dto.AtlasTwinNodeDetail;
import io.mrkuhne.mezo.api.dto.AtlasTwinRelated;
import io.mrkuhne.mezo.feature.atlas.twin.TwinAction;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** One node: where it comes from (detail) and what the owner does to it (confirm, reject, correct, delete). */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class TwinNodeService {

    static final int MAX_REASON = 300;

    private final TwinAssembler assembler;

    @Transactional(readOnly = true)
    public AtlasTwinNodeDetail detail(UUID owner, String kind, String id) {
        TwinContext ctx = assembler.context(owner);
        TwinAssembler.ResolvedItem resolved = resolve(ctx, kind, id);
        TwinDetailParts parts = resolved.source().detail(ctx, resolved.item());
        TwinAssembler.Picture picture = assembler.picture(ctx);
        Map<String, TwinItem> listed = picture.byId();
        List<AtlasTwinRelated> related = new ArrayList<>(parts.related());
        Set<String> known = new HashSet<>();
        related.forEach(r -> known.add(r.getId() + "|" + r.getRelation()));
        String self = resolved.item().node().getId();
        for (AtlasTwinEdge edge : assembler.edges(ctx, listed)) {
            if (!self.equals(edge.getFromId()) && !self.equals(edge.getToId())) {
                continue;
            }
            String other = self.equals(edge.getFromId()) ? edge.getToId() : edge.getFromId();
            TwinItem otherItem = listed.get(other);
            String relation = "graph".equals(edge.getOrigin()) ? "graph" : edge.getKind();
            if (otherItem != null && known.add(other + "|" + relation)) {
                related.add(AtlasTwinRelated.builder().id(other).kind(otherItem.node().getKind()).label(otherItem.node().getLabel())
                    .relation(relation).build());
            }
        }
        List<AtlasTwinEvidenceItem> evidence = new ArrayList<>(parts.evidence());
        return AtlasTwinNodeDetail.builder().node(resolved.item().node()).evidence(evidence).usage(parts.usage())
            .history(new ArrayList<>(parts.history())).related(related).build();
    }

    /** Runs the action through the owning store; the result is the node as the store now holds it (a retired snapshot when the store removed it). */
    @Transactional
    public AtlasTwinNode act(UUID owner, String kind, String id, TwinAction action, String text) {
        TwinContext ctx = assembler.context(owner);
        TwinAssembler.ResolvedItem resolved = resolve(ctx, kind, id);
        if (!resolved.item().advertises(action)) {
            throw TwinSource.unsupported();
        }
        Optional<TwinItem> after = resolved.source().act(ctx, resolved.item(), action, text);
        return after.map(TwinItem::node).orElseGet(() -> tombstone(resolved.item().node(), action));
    }

    /** The reason of a rejection: optional, at most {@value #MAX_REASON} characters. The stores behind the twin keep none, so it is validated and not stored. */
    public static String validReason(String reason) {
        if (reason == null || reason.isBlank()) {
            return null;
        }
        String stripped = reason.strip();
        if (stripped.length() > MAX_REASON) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_TWIN_TEXT_INVALID").build(), HttpStatus.BAD_REQUEST);
        }
        return stripped;
    }

    private TwinAssembler.ResolvedItem resolve(TwinContext ctx, String kind, String id) {
        return assembler.resolve(ctx, kind, id).orElseThrow(TwinSource::notFound);
    }

    private static AtlasTwinNode tombstone(AtlasTwinNode n, TwinAction action) {
        return AtlasTwinNode.builder().id(n.getId()).kind(n.getKind()).category("retired").label(n.getLabel()).detail(n.getDetail())
            .status(action == TwinAction.DELETE ? "deleted" : "rejected").retiredReason(action.wire()).confidenceLevel(n.getConfidenceLevel())
            .provenance(TwinNodes.provenance("retired", n.getProvenance().getOrigin(), n.getProvenance().getCreatedAt().toInstant(), null,
                null, "rejected", null))
            .evidenceRefs(new ArrayList<>(n.getEvidenceRefs())).revocable(false).allowedActions(new ArrayList<>())
            .sourceStore(n.getSourceStore()).domain(n.getDomain()).build();
    }
}
