package io.mrkuhne.mezo.feature.atlas.agent;

import io.mrkuhne.mezo.feature.chataction.service.ActionPayload;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandler;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Test-only {@code test_note}: executes fine but returns empty undo data, so it is not reversible. */
@Component
public class AgentNoteHandler implements ChatActionHandler, io.mrkuhne.mezo.feature.atlas.agent.service.AgentStepTraits {

    @Override
    public String planImpact() {
        return "adds_entry";
    }

    @Override
    public boolean planReversible() {
        return false;
    }

    @Override
    public String type() {
        return "test_note";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        return ActionPayload.of("name", new ActionPayload(input).requireText("name"));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        AgentProbeHandler.RUNS.computeIfAbsent(ref, k -> new java.util.concurrent.atomic.AtomicInteger()).incrementAndGet();
        return Map.of();
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "jegyzet " + payload.get("name");
    }
}
