package io.mrkuhne.mezo.feature.atlas.agent.controller;

import io.mrkuhne.mezo.api.controller.AtlasAgentApi;
import io.mrkuhne.mezo.api.dto.AtlasActionPlan;
import io.mrkuhne.mezo.feature.atlas.agent.config.AgentPlanEnabled;
import io.mrkuhne.mezo.feature.atlas.agent.service.AgentPlanService;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** /api/atlas/action-plans (mezo-r36n9.420) — mappings come from the generated {@link AtlasAgentApi}. */
@RestController
@RequiredArgsConstructor
@AgentPlanEnabled
public class AtlasAgentController implements AtlasAgentApi {

    private final AgentPlanService plans;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasActionPlan getAtlasActionPlan(UUID actionId) {
        return plans.view(currentUserId.get(), actionId);
    }

    @Override
    public AtlasActionPlan retryAtlasActionPlan(UUID actionId) {
        return plans.retry(currentUserId.get(), actionId);
    }
}
