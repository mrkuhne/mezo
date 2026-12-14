package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * The fake model of the Atlas eval (mezo-r36n9.485.1): fact-extraction calls are answered from the scenario's script
 * for the user text in the transcript; {@code extractFromAssistant} items are proposed only when Boop's reply is in
 * the transcript too — a naive extractor that believes the assistant, so the code's evidence gate is what is measured.
 * Every other call is the normal {@link FakeCompanionLlm}.
 */
public class AtlasScriptedLlm extends FakeCompanionLlm {

    record Script(String assistant, List<String> fromUser, List<String> fromAssistant) {
    }

    private final Map<String, Script> scripts = new ConcurrentHashMap<>();

    /** Registers the extractor answer for one user text; items are JSON objects already. */
    void script(String userText, String assistant, List<String> fromUser, List<String> fromAssistant) {
        scripts.put(userText, new Script(assistant, fromUser, fromAssistant));
    }

    void clear() {
        scripts.clear();
    }

    @Override
    public String complete(String systemPrompt, String message) {
        if (systemPrompt != null && systemPrompt.contains(FactExtractionService.EXTRACTION_MARKER)) {
            return extraction(message);
        }
        return super.complete(systemPrompt, message);
    }

    private String extraction(String transcript) {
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
        java.util.ArrayList<String> items = new java.util.ArrayList<>(hit.fromUser());
        if (hit.assistant() != null && !hit.assistant().isBlank() && transcript.contains(hit.assistant())) {
            items.addAll(hit.fromAssistant());
        }
        return "[" + String.join(",", items) + "]";
    }
}
