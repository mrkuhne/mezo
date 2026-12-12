package io.mrkuhne.mezo.feature.atlas.agent.service;

import io.mrkuhne.mezo.feature.atlas.agent.config.AgentPlanEnabled;
import io.mrkuhne.mezo.feature.atlas.agent.config.AgentPlanProperties;
import io.mrkuhne.mezo.feature.atlas.safety.config.GuardedHandlerPostProcessor;
import io.mrkuhne.mezo.feature.atlas.safety.service.HealthSafetyGuard;
import io.mrkuhne.mezo.feature.atlas.safety.service.SafetyVerdict;
import io.mrkuhne.mezo.feature.chataction.service.ActionPayload;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionErrors;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandler;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandlers;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * The multi-step plan card ({@code agent_plan}, mezo-r36n9.420): {@code {title, steps:[{index, type, args, dependsOn[],
 * line, impact, reversible, confirmationRequired}]}}. Each step is validated by its own handler's {@code prepare} (and the
 * health guard); one confirmation executes them in dependency order with a ledger (see {@link AgentPlanExecutor}).
 */
@Component
@RequiredArgsConstructor
@AgentPlanEnabled
public class AgentPlanHandler implements ChatActionHandler {

    public static final String TYPE = "agent_plan";

    /** Lazy: the registry is built from the handlers, this one included. */
    private final ObjectProvider<ChatActionHandlers> handlers;
    private final ObjectProvider<HealthSafetyGuard> guard;
    private final AgentPlanExecutor executor;
    private final AgentPlanProperties properties;

    @Override
    public String type() {
        return TYPE;
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        List<Map<String, Object>> raw = in.list("steps");
        if (raw.size() < properties.minSteps() || raw.size() > properties.maxSteps()) {
            throw ChatActionErrors.field("steps");
        }
        Integer[] indices = indices(raw);
        List<Integer> order = new ArrayList<>();
        for (int i = 0; i < raw.size(); i++) {
            order.add(i);
        }
        order.sort(Comparator.comparingInt(i -> indices[i]));
        ChatActionHandlers registry = handlers.getObject();
        List<AgentStep> steps = new ArrayList<>();
        for (int pos : order) {
            steps.add(step(owner, registry, raw.get(pos), pos, indices[pos]));
        }
        String title = in.has("title") ? in.text("title") : "Terv";
        return ActionPayload.of("title", title.length() > properties.maxTitleChars()
            ? title.substring(0, properties.maxTitleChars()) : title,
            "steps", steps.stream().map(AgentStep::toMap).toList());
    }

    /** Given indices must be exactly 1..n; absent ones come from the list order, never from arrival order. */
    private Integer[] indices(List<Map<String, Object>> raw) {
        Integer[] out = new Integer[raw.size()];
        Set<Integer> seen = new HashSet<>();
        for (int i = 0; i < raw.size(); i++) {
            ActionPayload s = new ActionPayload(raw.get(i));
            out[i] = s.has("index") ? s.requireInteger("index", 1, raw.size()) : i + 1;
            if (!seen.add(out[i])) {
                throw ChatActionErrors.field("steps[" + i + "].index");
            }
        }
        return out;
    }

    private AgentStep step(UUID owner, ChatActionHandlers registry, Map<String, Object> raw, int pos, int index) {
        String path = "steps[" + pos + "].";
        ActionPayload s = new ActionPayload(raw);
        String type = s.text("type");
        if (!AgentStepKinds.mayBeStep(type) || !registry.enabled(type)) {
            throw ChatActionErrors.field(path + "type");
        }
        List<Integer> deps = new ArrayList<>();
        if (raw.get("dependsOn") instanceof List<?> l) {
            for (Object o : l) {
                int dep = o instanceof Number n ? n.intValue() : -1;
                if (dep < 1 || dep >= index || deps.contains(dep)) {
                    throw ChatActionErrors.field(path + "dependsOn");
                }
                deps.add(dep);
            }
        } else if (raw.get("dependsOn") != null) {
            throw ChatActionErrors.field(path + "dependsOn");
        }
        Map<String, Object> args = new LinkedHashMap<>();
        if (raw.get("args") instanceof Map<?, ?> m) {
            m.forEach((k, v) -> args.put(String.valueOf(k), v));
        } else if (raw.get("args") != null) {
            throw ChatActionErrors.field(path + "args");
        }
        ChatActionHandler child = registry.require(type);
        Map<String, Object> prepared;
        try {
            prepared = new LinkedHashMap<>(child.prepare(owner, args));
        } catch (SystemRuntimeErrorException e) {
            String field = e.getStatus() == HttpStatus.BAD_REQUEST && !e.getMessages().isEmpty()
                ? e.getMessages().getFirst().getFieldName() : null;
            throw field != null ? ChatActionErrors.field(path + field) : e;
        }
        SafetyVerdict verdict = guard.getIfAvailable() == null ? SafetyVerdict.CLEAR : guard.getObject().check(owner, type, prepared);
        prepared.remove(GuardedHandlerPostProcessor.CONFIRMATION_REQUIRED);
        prepared.remove(GuardedHandlerPostProcessor.SAFETY_REASONS);
        return new AgentStep(index, type, prepared, List.copyOf(deps), child.line(prepared),
            child instanceof AgentStepTraits t ? t.planImpact() : AgentStepKinds.impact(type),
            child instanceof AgentStepTraits t ? t.planReversible() : AgentStepKinds.reversible(type), verdict.confirmationRequired(),
            verdict.confirmationRequired() ? GuardedHandlerPostProcessor.reasons(verdict) : List.of());
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        return executor.run(owner, ref, AgentStep.stepsOf(payload));
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        executor.undo(owner, new ActionPayload(undo).requireUuid("planId"), AgentStep.stepsOf(payload));
    }

    @Override
    public String line(Map<String, Object> payload) {
        List<AgentStep> steps = AgentStep.stepsOf(payload);
        return "terv: " + payload.get("title") + " (" + steps.size() + " lépés: "
            + steps.stream().map(s -> s.index() + ") " + s.line()).collect(Collectors.joining("; ")) + ")";
    }
}
