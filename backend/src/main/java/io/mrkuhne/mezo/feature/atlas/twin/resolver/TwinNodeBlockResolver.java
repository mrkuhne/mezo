package io.mrkuhne.mezo.feature.atlas.twin.resolver;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasInsightPayload;
import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResolver;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.twin.service.TwinNodeService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Block request kind {@code twin_node}: {@code { kind, id }} becomes one {@code insight} block that states what the twin
 * holds about the owner, in the store's own words, with the node's evidence refs and uncertainty. It is read by code
 * through {@link TwinNodeService}: owner-scoped, the data-use switches apply, a retired item is never shown as current,
 * and no model is involved (mezo-r36n9.420, cross-feature: twin → typed answer).
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class TwinNodeBlockResolver implements AtlasBlockResolver {

    public static final String KIND = "twin_node";
    static final String CATEGORY_RETIRED = "retired";
    static final int MAX_TEXT = 600;

    private final TwinNodeService nodes;

    @Override
    public Set<String> kinds() {
        return Set.of(KIND);
    }

    @Override
    public AtlasBlockResult resolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        Optional<String> kind = request.text("kind");
        Optional<String> id = request.text("id");
        if (kind.isEmpty() || id.isEmpty()) {
            return AtlasBlockResult.refused("missing_reference");
        }
        AtlasTwinNode node;
        try {
            node = nodes.detail(owner, kind.get(), id.get()).getNode();
        } catch (SystemRuntimeErrorException e) {
            return AtlasBlockResult.refused("not_found"); // unknown, someone else's, or its data-use domain is off
        }
        if (node == null || node.getLabel() == null || node.getLabel().isBlank()) {
            return AtlasBlockResult.refused("no_data");
        }
        if (CATEGORY_RETIRED.equals(node.getCategory())) {
            return AtlasBlockResult.refused("retired");
        }
        String text = text(node);
        List<AtlasEvidenceRef> evidence = node.getEvidenceRefs() == null ? List.of() : node.getEvidenceRefs();
        AtlasBlock block = AtlasBlocks.of(StandardBlockPayloads.INSIGHT, title(context), text,
            AtlasInsightPayload.builder().text(text).basis(basis(node)).build(), evidence, node.getUncertainty());
        return AtlasBlockResult.of(block, evidence, text);
    }

    private static String text(AtlasTwinNode node) {
        String detail = node.getDetail();
        String text = detail == null || detail.isBlank() ? node.getLabel().strip() : node.getLabel().strip() + " " + detail.strip();
        return text.length() <= MAX_TEXT ? text : text.substring(0, MAX_TEXT - 1).stripTrailing() + "…";
    }

    /** The insight's basis from the node's provenance; an unknown source reads as the owner's own statement. */
    static String basis(AtlasTwinNode node) {
        String source = node.getProvenance() == null ? null : node.getProvenance().getSource();
        if (source == null) {
            return "stated";
        }
        return switch (source) {
            case "measured", "computed" -> "measured";
            case "statistical" -> "statistical";
            case "model_hypothesis" -> "model_text";
            default -> "stated";
        };
    }

    private static String title(AtlasResolveContext context) {
        return "en".equals(context.language()) ? "What I know about you" : "Amit tudok rólad";
    }
}
