package io.mrkuhne.mezo.feature.atlas.dashboard.controller;

import io.mrkuhne.mezo.api.controller.AtlasDashboardApi;
import io.mrkuhne.mezo.api.dto.AtlasDashboardDecision;
import io.mrkuhne.mezo.api.dto.AtlasDashboardPreference;
import io.mrkuhne.mezo.feature.atlas.dashboard.service.DashboardDecisionService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.LocalDate;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** /api/atlas/dashboard-decision and /api/atlas/dashboard-preference (mezo-r36n9.420 W2) — mappings come from {@link AtlasDashboardApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_LIVING_SWITCH, FeaturesConfiguration.ATLAS_DASHBOARD_SWITCH},
    havingValue = "true")
public class AtlasDashboardController implements AtlasDashboardApi {

    private final DashboardDecisionService service;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasDashboardDecision getAtlasDashboardDecision(LocalDate date) {
        return service.decide(currentUserId.get(), date);
    }

    @Override
    public AtlasDashboardPreference getAtlasDashboardPreference() {
        return AtlasDashboardPreference.builder().personalised(service.personalised(currentUserId.get())).build();
    }

    @Override
    public AtlasDashboardPreference putAtlasDashboardPreference(AtlasDashboardPreference body) {
        return AtlasDashboardPreference.builder()
            .personalised(service.setPersonalised(currentUserId.get(), Boolean.TRUE.equals(body.getPersonalised()))).build();
    }
}
