package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * The scenario's scripted extractor answers (mezo-r36n9.485.1), shared by the fake model (deterministic tier) and the
 * real-model wrapper (live tier). {@code fromAssistant} items are proposed only when Boop's reply is in the transcript
 * — a naive extractor that believes the assistant, so the code's evidence gate is what is measured.
 */
public final class AtlasScriptBook {

    record Script(String assistant, List<String> fromUser, List<String> fromAssistant) {
    }

    private final Map<String, Script> scripts = new ConcurrentHashMap<>();
    private volatile boolean active = true;

    void script(String userText, String assistant, List<String> fromUser, List<String> fromAssistant) {
        scripts.put(userText, new Script(assistant, fromUser, fromAssistant));
    }

    void clear() {
        scripts.clear();
    }

    /** Live tier: off = extraction goes to the real model. */
    void active(boolean active) {
        this.active = active;
    }

    /** The scripted answer for an extraction call, or null when this call is not scripted. */
    String answer(String systemPrompt, String transcript) {
        if (!active || systemPrompt == null || !systemPrompt.contains(FactExtractionService.EXTRACTION_MARKER)) {
            return null;
        }
        Script hit = null;
        int longest = -1;
        for (Map.Entry<String, Script> entry : scripts.entrySet()) {
            if (transcript.contains(entry.getKey()) && entry.getKey().length() > longest) {
                hit = entry.getValue();
                longest = entry.getKey().length();
            }
        }
        if (hit == null) {
            return "[]";
        }
        List<String> items = new ArrayList<>(hit.fromUser());
        if (hit.assistant() != null && !hit.assistant().isBlank() && transcript.contains(hit.assistant())) {
            items.addAll(hit.fromAssistant());
        }
        return "[" + String.join(",", items) + "]";
    }
}
