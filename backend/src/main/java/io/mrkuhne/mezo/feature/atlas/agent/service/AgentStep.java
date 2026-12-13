package io.mrkuhne.mezo.feature.atlas.agent.service;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** One validated step of a plan card, as it sits in the card's payload. */
public record AgentStep(int index, String type, Map<String, Object> args, List<Integer> dependsOn, String line,
                        String impact, boolean reversible, boolean confirmationRequired,
                        List<Map<String, Object>> safetyReasons) {

    public Map<String, Object> toMap() {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("index", index);
        m.put("type", type);
        m.put("args", args);
        m.put("dependsOn", dependsOn);
        m.put("line", line);
        m.put("impact", impact);
        m.put("reversible", reversible);
        m.put("confirmationRequired", confirmationRequired);
        if (!safetyReasons.isEmpty()) {
            m.put("safetyReasons", safetyReasons);
        }
        return m;
    }

    /** Reads a step back from the stored payload (written by {@link #toMap}). */
    @SuppressWarnings("unchecked")
    public static AgentStep of(Map<String, Object> m) {
        List<Integer> deps = new ArrayList<>();
        if (m.get("dependsOn") instanceof List<?> l) {
            l.forEach(o -> deps.add(((Number) o).intValue()));
        }
        return new AgentStep(((Number) m.get("index")).intValue(), String.valueOf(m.get("type")),
            (Map<String, Object>) m.get("args"), List.copyOf(deps), String.valueOf(m.get("line")),
            String.valueOf(m.get("impact")), Boolean.TRUE.equals(m.get("reversible")),
            Boolean.TRUE.equals(m.get("confirmationRequired")),
            m.get("safetyReasons") instanceof List<?> r ? (List<Map<String, Object>>) r : List.of());
    }

    /** The steps of a stored plan payload, in index order. */
    @SuppressWarnings("unchecked")
    public static List<AgentStep> stepsOf(Map<String, Object> payload) {
        List<AgentStep> out = new ArrayList<>();
        if (payload.get("steps") instanceof List<?> l) {
            l.forEach(o -> out.add(of((Map<String, Object>) o)));
        }
        out.sort(java.util.Comparator.comparingInt(AgentStep::index));
        return out;
    }
}
