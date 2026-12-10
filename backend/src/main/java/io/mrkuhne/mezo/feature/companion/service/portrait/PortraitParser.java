package io.mrkuhne.mezo.feature.companion.service.portrait;

import io.mrkuhne.mezo.feature.companion.entity.PortraitGroup;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * Reads the model's portrait answer defensively: the first JSON object in the reply, never an
 * exception. Anything unusable simply is not there — unknown fact ids, groups outside the four topics,
 * art off the allow-list (falls back), a fact claimed by two groups (first wins).
 */
public final class PortraitParser {

    private static final Set<String> TOPICS = Set.of("health", "train", "fuel", "life");
    private static final int MAX_NAME = 24;
    private static final ObjectMapper MAPPER = new ObjectMapper();

    private PortraitParser() {}

    public record Parsed(String text, List<PortraitGroup> groups) {
        /** Nothing usable came out of the answer. */
        public boolean isEmpty() {
            return text == null && groups.isEmpty();
        }
    }

    public static Parsed parse(String raw, Set<UUID> knownIds) {
        JsonNode root = firstObject(raw);
        if (root == null) {
            return new Parsed(null, List.of());
        }
        String text = null;
        JsonNode textNode = root.get("text");
        if (textNode != null && textNode.isString()) {
            String trimmed = textNode.asString().trim();
            text = trimmed.isEmpty() ? null : trimmed;
        }
        List<PortraitGroup> groups = new ArrayList<>();
        Set<UUID> claimed = new HashSet<>();
        JsonNode groupsNode = root.get("groups");
        if (groupsNode != null && groupsNode.isArray()) {
            for (JsonNode g : groupsNode) {
                PortraitGroup group = group(g, knownIds, claimed);
                if (group != null) {
                    groups.add(group);
                }
            }
        }
        return new Parsed(text, List.copyOf(groups));
    }

    private static PortraitGroup group(JsonNode g, Set<UUID> knownIds, Set<UUID> claimed) {
        if (g == null || !g.isObject()) {
            return null;
        }
        String topic = string(g.get("topic"));
        String name = string(g.get("name"));
        if (topic == null || !TOPICS.contains(topic) || name == null) {
            return null;
        }
        if (name.length() > MAX_NAME) {
            name = name.substring(0, MAX_NAME).trim();
        }
        List<UUID> ids = new ArrayList<>();
        Set<UUID> mine = new LinkedHashSet<>();
        JsonNode idsNode = g.get("factIds");
        if (idsNode != null && idsNode.isArray()) {
            for (JsonNode idNode : idsNode) {
                UUID id = uuid(string(idNode));
                if (id != null && knownIds.contains(id) && !claimed.contains(id) && mine.add(id)) {
                    ids.add(id);
                }
            }
        }
        if (ids.isEmpty() || name.isEmpty()) {
            return null;
        }
        claimed.addAll(ids);
        return new PortraitGroup(topic, name, PortraitArt.normalize(string(g.get("art"))), List.copyOf(ids));
    }

    private static String string(JsonNode node) {
        if (node == null || !node.isString()) {
            return null;
        }
        String trimmed = node.asString().trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private static UUID uuid(String value) {
        if (value == null) {
            return null;
        }
        try {
            return UUID.fromString(value);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    /** The first balanced {...} that parses as a JSON object; models love to wrap JSON in prose or fences. */
    private static JsonNode firstObject(String raw) {
        if (raw == null) {
            return null;
        }
        int from = raw.indexOf('{');
        while (from >= 0) {
            int end = matchingBrace(raw, from);
            if (end > 0) {
                try {
                    JsonNode node = MAPPER.readTree(raw.substring(from, end + 1));
                    if (node != null && node.isObject()) {
                        return node;
                    }
                } catch (RuntimeException e) {
                    // not JSON after all — try the next opening brace
                }
            }
            from = raw.indexOf('{', from + 1);
        }
        return null;
    }

    private static int matchingBrace(String s, int open) {
        int depth = 0;
        boolean inString = false;
        for (int i = open; i < s.length(); i++) {
            char c = s.charAt(i);
            if (inString) {
                if (c == '\\') {
                    i++;
                } else if (c == '"') {
                    inString = false;
                }
            } else if (c == '"') {
                inString = true;
            } else if (c == '{') {
                depth++;
            } else if (c == '}' && --depth == 0) {
                return i;
            }
        }
        return -1;
    }
}
