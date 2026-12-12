package io.mrkuhne.mezo.feature.atlas.agent.tools;

import io.mrkuhne.mezo.feature.atlas.agent.config.AgentPlanEnabled;
import io.mrkuhne.mezo.feature.atlas.agent.service.AgentPlanHandler;
import io.mrkuhne.mezo.feature.atlas.core.turn.AtlasTurnTools;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandlers;
import java.util.Arrays;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.support.ToolCallbacks;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.stereotype.Component;

/** Offers {@code propose_agent_plan} to the chat turn through the core SPI, only while the plan card type is enabled. */
@Component
@RequiredArgsConstructor
@AgentPlanEnabled
public class AgentPlanTurnTools implements AtlasTurnTools {

    private final AgentPlanTools tools;
    private final ChatActionHandlers handlers;

    @Override
    public List<ToolCallback> tools() {
        return handlers.enabled(AgentPlanHandler.TYPE) ? Arrays.asList(ToolCallbacks.from(tools)) : List.of();
    }
}
