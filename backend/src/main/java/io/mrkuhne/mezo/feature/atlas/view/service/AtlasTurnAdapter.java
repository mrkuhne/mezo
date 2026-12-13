package io.mrkuhne.mezo.feature.atlas.view.service;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasTurnGuidanceService;
import io.mrkuhne.mezo.feature.atlas.core.turn.AtlasTurnTools;
import io.mrkuhne.mezo.feature.companion.port.AtlasTurnPort;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Supplies the companion's {@link AtlasTurnPort}: the tools of every capability, their guidance and the stored view. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class AtlasTurnAdapter implements AtlasTurnPort {

    private final ObjectProvider<AtlasTurnTools> toolBeans;
    private final AtlasTurnGuidanceService guidance;
    private final AtlasViewStore store;

    @Override
    public List<ToolCallback> tools() {
        List<ToolCallback> all = new ArrayList<>();
        toolBeans.orderedStream().forEach(bean -> all.addAll(bean.tools()));
        return List.copyOf(all);
    }

    @Override
    public String turnGuidance(UUID owner, String userMessage) {
        return guidance.collect(owner, userMessage);
    }

    @Override
    public AtlasResponse store(UUID owner, UUID conversationId, UUID messageId, List<Object> drafts) {
        return store.store(owner, conversationId, messageId, drafts);
    }

    @Override
    public Map<UUID, AtlasResponse> forMessages(UUID owner, Collection<UUID> messageIds) {
        return store.forMessages(owner, messageIds);
    }

    @Override
    public String withoutMarkers(String answer) {
        if (answer == null || !MARKER.matcher(answer).find()) {
            return answer;
        }
        String kept = answer.lines().filter(line -> !MARKER.matcher(line).lookingAt()).collect(Collectors.joining("\n"));
        return MARKER.matcher(kept.isBlank() ? answer : kept).replaceAll(" ").strip();
    }
}
