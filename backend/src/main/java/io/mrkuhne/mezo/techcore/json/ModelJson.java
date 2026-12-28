package io.mrkuhne.mezo.techcore.json;

import java.util.ArrayDeque;
import java.util.Deque;
import java.util.LinkedHashMap;
import java.util.Map;
import lombok.extern.slf4j.Slf4j;
import tools.jackson.core.JacksonException;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.node.ArrayNode;
import tools.jackson.databind.node.ObjectNode;

/**
 * Tolerant reader for JSON a model wrote (mezo-r36n9.573). Strict parse first; only when that fails are the known slips
 * repaired: text around the JSON, a closer that matches nothing, a plain quote closing a Hungarian „ quotation. It never
 * adds a bracket, key or value, so a truncated answer still fails with the strict parser's own exception. Keys are
 * trimmed. The answer's text is never logged.
 */
@Slf4j
public final class ModelJson {

    private ModelJson() {
    }

    public static JsonNode readTree(ObjectMapper mapper, String raw) {
        return mapper.readTree(clean(mapper, raw));
    }

    public static <T> T readValue(ObjectMapper mapper, String raw, Class<T> type) {
        return mapper.readValue(clean(mapper, raw), type);
    }

    public static <T> T readValue(ObjectMapper mapper, String raw, TypeReference<T> type) {
        return mapper.readValue(clean(mapper, raw), type);
    }

    /** {@code raw} itself when it is valid and its keys are clean; else the repaired text; throws the strict error. */
    private static String clean(ObjectMapper mapper, String raw) {
        JacksonException strict;
        try {
            return trimmed(mapper, raw, mapper.readTree(raw));
        } catch (JacksonException e) {
            strict = e;
        }
        try {
            String repaired = repair(raw);
            String result = trimmed(mapper, repaired, mapper.readTree(repaired));
            log.info("Model JSON repaired ({} -> {} chars)", raw.length(), repaired.length());
            return result;
        } catch (JacksonException again) {
            throw strict;
        }
    }

    private static String trimmed(ObjectMapper mapper, String text, JsonNode node) {
        return trimKeys(node) ? mapper.writeValueAsString(node) : text;
    }

    /** One left-to-right pass over the outermost {@code {…}} / {@code […]} of the answer. */
    private static String repair(String raw) {
        int start = firstOf(raw, raw.indexOf('{'), raw.indexOf('['));
        int end = Math.max(raw.lastIndexOf('}'), raw.lastIndexOf(']'));
        if (start < 0 || end <= start) {
            return raw;
        }
        String json = raw.substring(start, end + 1);
        StringBuilder out = new StringBuilder(json.length());
        Deque<Character> open = new ArrayDeque<>();
        boolean inString = false;
        int quotations = 0;
        for (int i = 0; i < json.length(); i++) {
            char c = json.charAt(i);
            if (inString) {
                if (c == '\\' && i + 1 < json.length()) {
                    out.append(c).append(json.charAt(++i));
                    continue;
                }
                if (c == '„') {
                    quotations++;
                } else if ((c == '”' || c == '“') && quotations > 0) {
                    quotations--;
                } else if (c == '"') {
                    if (quotations > 0 && !endsString(json, i + 1)) {
                        quotations--;
                        out.append('\\');
                    } else {
                        inString = false;
                    }
                }
            } else if (c == '"') {
                inString = true;
                quotations = 0;
            } else if (c == '{' || c == '[') {
                open.push(c == '{' ? '}' : ']');
            } else if (c == '}' || c == ']') {
                // a closer that matches nothing, or one that would close the whole answer although a sibling follows
                if (open.isEmpty() || open.peek() != c || (open.size() == 1 && next(json, i + 1) == ',')) {
                    continue;
                }
                open.pop();
            }
            out.append(c);
        }
        return out.toString();
    }

    private static int firstOf(String raw, int a, int b) {
        if (a < 0) {
            return b;
        }
        return b < 0 ? a : Math.min(a, b);
    }

    /** Whether the quote before {@code from} is where the JSON string really ends. */
    private static boolean endsString(String json, int from) {
        int i = skipBlank(json, from);
        if (i >= json.length()) {
            return true;
        }
        char c = json.charAt(i);
        if (c == ':' || c == '}' || c == ']') {
            return true;
        }
        char after = next(json, i + 1);
        return c == ',' && (after == '"' || after == '{' || after == '[');
    }

    private static int skipBlank(String s, int i) {
        while (i < s.length() && Character.isWhitespace(s.charAt(i))) {
            i++;
        }
        return i;
    }

    private static char next(String s, int from) {
        int i = skipBlank(s, from);
        return i < s.length() ? s.charAt(i) : 0;
    }

    /** Strips padded object keys in place; true when anything changed. */
    private static boolean trimKeys(JsonNode node) {
        boolean changed = false;
        if (node instanceof ObjectNode object) {
            Map<String, JsonNode> fields = new LinkedHashMap<>();
            for (Map.Entry<String, JsonNode> e : object.properties()) {
                changed |= trimKeys(e.getValue());
                changed |= !e.getKey().equals(e.getKey().strip());
                fields.put(e.getKey().strip(), e.getValue());
            }
            if (changed) {
                object.removeAll();
                fields.forEach(object::set);
            }
        } else if (node instanceof ArrayNode array) {
            for (JsonNode child : array) {
                changed |= trimKeys(child);
            }
        }
        return changed;
    }
}
