package io.mrkuhne.mezo.feature.atlas.view.controller;

import io.mrkuhne.mezo.api.controller.AtlasViewApi;
import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasViewKindList;
import io.mrkuhne.mezo.api.dto.AtlasViewMetricList;
import io.mrkuhne.mezo.api.dto.AtlasViewRequest;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.view.service.AtlasViewService;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewCatalogService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** /api/atlas/views (mezo-r36n9.420) — mappings come from the generated {@link AtlasViewApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class AtlasViewController implements AtlasViewApi {

    private final AtlasViewService views;
    private final ViewCatalogService catalog;
    private final AtlasLanguage language;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasResponse createAtlasView(AtlasViewRequest request) {
        return views.compose(currentUserId.get(), request);
    }

    @Override
    public AtlasViewKindList listAtlasViewKinds() {
        UUID owner = currentUserId.get();
        return AtlasViewKindList.builder().kinds(new java.util.ArrayList<>(catalog.kinds(language.of(owner)))).build();
    }

    @Override
    public AtlasViewMetricList listAtlasViewMetrics() {
        UUID owner = currentUserId.get();
        return AtlasViewMetricList.builder().metrics(new java.util.ArrayList<>(catalog.metrics(owner, language.of(owner)))).build();
    }
}
