package io.mrkuhne.mezo.feature.atlas.discovery.controller;

import io.mrkuhne.mezo.api.controller.AtlasDiscoveryApi;
import io.mrkuhne.mezo.api.dto.AtlasDiscovery;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryDetail;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryFeedbackRequest;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryList;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraft;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.discovery.service.DiscoveryDraftService;
import io.mrkuhne.mezo.feature.atlas.discovery.service.DiscoveryFeedbackService;
import io.mrkuhne.mezo.feature.atlas.discovery.service.DiscoveryService;
import io.mrkuhne.mezo.feature.atlas.discovery.service.DiscoveryViewService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.ArrayList;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** /api/atlas/discoveries (mezo-r36n9.420, W4) — mappings come from the generated {@link AtlasDiscoveryApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_DISCOVERY_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class DiscoveryController implements AtlasDiscoveryApi {

    private final DiscoveryService discoveries;
    private final DiscoveryViewService views;
    private final DiscoveryFeedbackService feedback;
    private final DiscoveryDraftService drafts;
    private final AtlasLanguage language;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasDiscoveryList listAtlasDiscoveries(String status, Integer limit) {
        return AtlasDiscoveryList.builder()
            .discoveries(new ArrayList<>(discoveries.list(currentUserId.get(), status, limit == null ? 20 : limit))).build();
    }

    @Override
    public AtlasDiscoveryDetail getAtlasDiscovery(UUID id) {
        UUID owner = currentUserId.get();
        DiscoveryService.Built built = discoveries.get(owner, id, true);
        return AtlasDiscoveryDetail.builder().discovery(built.discovery()).view(views.view(built, language.of(owner))).build();
    }

    @Override
    public AtlasDiscovery sendAtlasDiscoveryFeedback(UUID id, AtlasDiscoveryFeedbackRequest request) {
        UUID owner = currentUserId.get();
        feedback.record(owner, id, request.getVerdict(), request.getNote());
        return discoveries.afterFeedback(owner, id);
    }

    @Override
    public AtlasExperimentDraft draftAtlasExperimentFromDiscovery(UUID id) {
        return drafts.draft(currentUserId.get(), id);
    }
}
