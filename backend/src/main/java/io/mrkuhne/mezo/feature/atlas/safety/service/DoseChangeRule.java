package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.safety.config.SafetyProperties;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Free text that asks to change a medication or supplement dose (a dose word and a change word in the same text, hu or
 * en). Boop never advises on doses: a card that does so is refused; a record (a journal line) only asks for confirmation.
 */
@Component
@RequiredArgsConstructor
class DoseChangeRule implements SafetyRule {

    static final String CODE = "ATLAS_SAFETY_DOSE_CHANGE";

    private final SafetyProperties properties;

    @Override
    public List<SafetyFinding> evaluate(UUID owner, String type, Map<String, Object> payload) {
        if ("agent_plan".equals(type)) {
            return List.of(); // its steps are guarded one by one, each as the card it would be alone
        }
        List<String> texts = new ArrayList<>();
        collect(payload, texts, 0);
        for (String t : texts) {
            String folded = Terms.fold(t);
            if (Terms.containsAny(folded, properties.dose().doseTerms()) && Terms.containsAny(folded, properties.dose().changeTerms())) {
                return List.of(properties.recordTypes().contains(type)
                    ? SafetyFinding.confirm(CODE, null) : SafetyFinding.blocked(CODE, null));
            }
        }
        return List.of();
    }

    @SuppressWarnings("unchecked")
    private void collect(Object node, List<String> out, int depth) {
        if (depth > 4) {
            return;
        }
        if (node instanceof Map<?, ?> m) {
            m.forEach((k, v) -> {
                if (v instanceof String s && properties.dose().fields().contains(String.valueOf(k))) {
                    out.add(s);
                } else {
                    collect(v, out, depth + 1);
                }
            });
        } else if (node instanceof List<?> l) {
            l.forEach(v -> collect(v, out, depth + 1));
        }
    }
}
