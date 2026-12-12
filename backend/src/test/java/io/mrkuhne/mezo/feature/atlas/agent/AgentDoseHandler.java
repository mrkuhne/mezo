package io.mrkuhne.mezo.feature.atlas.agent;

import io.mrkuhne.mezo.feature.chataction.service.ActionPayload;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandler;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Test-only {@code test_dose}: a "do" card (not a record) with a free-text field, to see the guard refuse it. */
@Component
public class AgentDoseHandler implements ChatActionHandler {

    @Override
    public String type() {
        return "test_dose";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        return ActionPayload.of("text", new ActionPayload(input).requireText("text"));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        return Map.of("ref", ref.toString());
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "adag " + payload.get("text");
    }
}
