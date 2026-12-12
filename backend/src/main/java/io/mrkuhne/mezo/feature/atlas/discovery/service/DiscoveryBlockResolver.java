package io.mrkuhne.mezo.feature.atlas.discovery.service;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResolver;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Block request kind {@code discovery} (param {@code id}): the blocks of one listable discovery. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_DISCOVERY_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class DiscoveryBlockResolver implements AtlasBlockResolver {

    public static final String KIND = "discovery";

    private final DiscoveryService discoveries;
    private final DiscoveryViewService views;
    private final AtlasLanguage language;

    @Override
    public Set<String> kinds() {
        return Set.of(KIND);
    }

    @Override
    public AtlasBlockResult resolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        UUID id = request.uuid("id").orElse(null);
        if (id == null) {
            return AtlasBlockResult.refused("id is missing");
        }
        return discoveries.find(owner, id).map(b -> {
            AtlasResponse view = views.view(b, language.of(owner));
            return AtlasBlockResult.of(view.getBlocks().getFirst(), view.getEvidence(), b.discovery().getStatement());
        }).orElseGet(() -> AtlasBlockResult.refused("no such discovery"));
    }
}
