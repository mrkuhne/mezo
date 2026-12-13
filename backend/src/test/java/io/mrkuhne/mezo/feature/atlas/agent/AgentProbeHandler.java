package io.mrkuhne.mezo.feature.atlas.agent;

import io.mrkuhne.mezo.feature.chataction.service.ActionPayload;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionErrors;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandler;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import org.springframework.stereotype.Component;

/**
 * Test-only card types: {@code test_probe} (reversible, can be made to fail on execute or refuse its undo, remembers every
 * run and undo) and {@code test_note} (writes nothing back: empty undo data, so never reversible).
 */
@Component
public class AgentProbeHandler implements ChatActionHandler, io.mrkuhne.mezo.feature.atlas.agent.service.AgentStepTraits {

    @Override
    public String planImpact() {
        return "changes_state";
    }

    @Override
    public boolean planReversible() {
        return true;
    }

    public static final AtomicBoolean FAIL_EXECUTE = new AtomicBoolean();
    public static final AtomicBoolean REFUSE_UNDO_OF_B = new AtomicBoolean();
    /** While set, {@code prepare} refuses: what the guard or the handler does when a step is no longer allowed. */
    public static final AtomicBoolean REFUSE_PREPARE = new AtomicBoolean();
    public static final ConcurrentHashMap<UUID, AtomicInteger> RUNS = new ConcurrentHashMap<>();
    public static final List<String> UNDONE_ORDER = Collections.synchronizedList(new ArrayList<>());

    public static void reset() {
        FAIL_EXECUTE.set(false);
        REFUSE_UNDO_OF_B.set(false);
        REFUSE_PREPARE.set(false);
        RUNS.clear();
        UNDONE_ORDER.clear();
    }

    @Override
    public String type() {
        return "test_probe";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        if (REFUSE_PREPARE.get()) {
            throw ChatActionErrors.stale("TEST_PROBE_NO_LONGER_ALLOWED");
        }
        ActionPayload in = new ActionPayload(input);
        return ActionPayload.of("name", in.requireText("name"), "fails", in.has("fails") ? in.text("fails") : null);
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        RUNS.computeIfAbsent(ref, k -> new AtomicInteger()).incrementAndGet();
        if ("yes".equals(payload.get("fails")) && FAIL_EXECUTE.get()) {
            throw ChatActionErrors.stale("CHAT_ACTION_UNAVAILABLE");
        }
        return ActionPayload.of("ref", ref.toString(), "name", payload.get("name"));
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        if (REFUSE_UNDO_OF_B.get() && "B".equals(payload.get("name"))) {
            throw ChatActionErrors.changed();
        }
        UNDONE_ORDER.add(String.valueOf(payload.get("name")));
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "próba " + payload.get("name");
    }
}
