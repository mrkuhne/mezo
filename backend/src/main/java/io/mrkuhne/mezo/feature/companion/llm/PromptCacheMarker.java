package io.mrkuhne.mezo.feature.companion.llm;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.node.ArrayNode;
import tools.jackson.databind.node.ObjectNode;

/**
 * Marks the stable leading system prefix of a Chat Completions body as an explicit prompt-cache
 * breakpoint (mezo-r36n9.453). GPT-5.6's implicit mode writes the cache only at the end of the LATEST
 * eligible message, so a static system prompt followed by a changing question is never reusable on its
 * own — measured in llm_log: the first two questions of a burst read 0 cached tokens. An explicit
 * {@code prompt_cache_breakpoint} on the system message's last text part makes that prefix a cache entry.
 *
 * <p>Only consecutive {@code system}/{@code developer} messages at the very start are marked: the
 * volatile turn context rides a system message AFTER the user's turn (mezo-r36n9.391) and must never
 * be written. At most three explicit breakpoints, because implicit mode keeps the fourth write slot.
 * The text itself is never altered — a single changed byte is a cache miss.
 */
final class PromptCacheMarker {

    static final int MAX_EXPLICIT_BREAKPOINTS = 3;

    private PromptCacheMarker() {
    }

    static ObjectNode mark(ObjectNode body, int leadingSystemMessages) {
        body.putObject("prompt_cache_options").put("mode", "implicit");
        JsonNode messages = body.get("messages");
        if (!(messages instanceof ArrayNode list)) {
            return body;
        }
        int limit = Math.min(leadingSystemMessages, MAX_EXPLICIT_BREAKPOINTS);
        for (int i = 0; i < list.size() && i < limit; i++) {
            if (!(list.get(i) instanceof ObjectNode message) || !isSystem(message)) {
                break;
            }
            markLastTextPart(message);
        }
        return body;
    }

    private static boolean isSystem(ObjectNode message) {
        String role = message.path("role").asString("");
        return "system".equals(role) || "developer".equals(role);
    }

    private static void markLastTextPart(ObjectNode message) {
        JsonNode content = message.get("content");
        if (content != null && content.isString()) {
            ArrayNode parts = message.putArray("content");
            parts.addObject().put("type", "text").put("text", content.asString());
            content = parts;
        }
        if (!(content instanceof ArrayNode parts)) {
            return;
        }
        for (int i = parts.size() - 1; i >= 0; i--) {
            if (parts.get(i) instanceof ObjectNode part && "text".equals(part.path("type").asString(""))) {
                part.putObject("prompt_cache_breakpoint").put("mode", "explicit");
                return;
            }
        }
    }
}
