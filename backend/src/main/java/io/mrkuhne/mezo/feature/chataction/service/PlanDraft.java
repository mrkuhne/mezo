package io.mrkuhne.mezo.feature.chataction.service;

import java.time.Duration;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;

/** What the plan cards (habit, recipe, Rutin, menu, experiment; mezo-r36n9.414) share. */
public final class PlanDraft {

    /** Input key: the payload of the open card a correction replaces. */
    public static final String PREVIOUS = "previous";
    /** Payload key: the fields that moved since that card; the phone marks them „változott". */
    public static final String CHANGED = "changed";
    /** He may think about a plan for days; what it stands on is checked again at the tap. */
    public static final Duration VALID_FOR = Duration.ofDays(7);

    private PlanDraft() {
    }

    @SuppressWarnings("unchecked")
    public static Map<String, Object> previous(Map<String, Object> input) {
        return input.get(PREVIOUS) instanceof Map<?, ?> m ? (Map<String, Object>) m : Map.of();
    }

    /** The new words over the open card: a field not mentioned keeps its value. */
    public static ActionPayload merged(Map<String, Object> input) {
        Map<String, Object> out = new HashMap<>(previous(input));
        input.forEach((k, v) -> {
            if (v != null && !PREVIOUS.equals(k)) {
                out.put(k, v);
            }
        });
        out.remove(CHANGED);
        return new ActionPayload(out);
    }

    /** {@code now}, with the {@code keys} that differ from the previous card named; unmarked on a first card. */
    public static Map<String, Object> marked(Map<String, Object> input, Map<String, Object> now, String... keys) {
        Map<String, Object> prev = previous(input);
        if (prev.isEmpty()) {
            return now;
        }
        List<String> changed = new ArrayList<>();
        for (String k : keys) {
            if (!Objects.equals(text(prev.get(k)), text(now.get(k)))) {
                changed.add(k);
            }
        }
        if (!changed.isEmpty()) {
            now.put(CHANGED, changed);
        }
        return now;
    }

    /** A value as compared: the stored card gives 14 back as 14 or 14.0. */
    private static String text(Object v) {
        return v instanceof Number n ? java.math.BigDecimal.valueOf(n.doubleValue()).stripTrailingZeros().toPlainString()
            : v == null ? null : v.toString();
    }
}
