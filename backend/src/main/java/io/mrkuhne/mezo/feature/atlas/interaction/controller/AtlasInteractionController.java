package io.mrkuhne.mezo.feature.atlas.interaction.controller;

import io.mrkuhne.mezo.api.controller.AtlasInteractionApi;
import io.mrkuhne.mezo.api.dto.AtlasInteraction;
import io.mrkuhne.mezo.api.dto.AtlasInteractionRequest;
import io.mrkuhne.mezo.feature.atlas.interaction.service.InteractionService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** /api/atlas/interactions (mezo-r36n9.420) — mappings come from the generated {@link AtlasInteractionApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_INTERACTION_SWITCH, havingValue = "true")
public class AtlasInteractionController implements AtlasInteractionApi {

    private final InteractionService interactions;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasInteraction createAtlasInteraction(AtlasInteractionRequest request) {
        return interactions.create(currentUserId.get(), request);
    }

    @Override
    public AtlasInteraction getAtlasInteraction(UUID interactionId) {
        return interactions.get(currentUserId.get(), interactionId);
    }
}
