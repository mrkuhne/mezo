package io.mrkuhne.mezo.feature.atlas.core.service;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.config.AtlasProperties;
import io.mrkuhne.mezo.feature.atlas.core.text.AtlasTextGuard;
import jakarta.validation.ConstraintViolation;
import jakarta.validation.Validator;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/**
 * Decides whether a block may reach a client: its type is declared by some {@link AtlasBlockPayloads} bean, it has a
 * plain-text fallback, its payload converts STRICTLY (unknown properties fail) into the declared class and passes Bean
 * Validation, and every string in it passes the text guard. Violations are stable codes with a path, never the text.
 */
@Service
public class AtlasBlockValidator {

    private static final JsonMapper STRICT = JsonMapper.builder()
        .enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES)
        .build();

    private final ObjectProvider<AtlasBlockPayloads> payloads;
    private final Validator validator;
    private final AtlasProperties properties;

    public AtlasBlockValidator(ObjectProvider<AtlasBlockPayloads> payloads, Validator validator, AtlasProperties properties) {
        this.payloads = payloads;
        this.validator = validator;
        this.properties = properties;
    }

    /** Empty means valid. */
    public List<String> violations(AtlasBlock block) {
        List<String> found = new ArrayList<>();
        if (block == null) {
            found.add("block_missing");
            return found;
        }
        int maxText = properties.blocks().maxTextChars();
        if (block.getType() == null || block.getType().isBlank()) {
            found.add("type_missing");
        }
        if (block.getFallbackText() == null || block.getFallbackText().isBlank()) {
            found.add("fallback_missing");
        }
        guard("fallbackText", block.getFallbackText(), maxText, found);
        guard("title", block.getTitle(), maxText, found);

        Class<?> payloadType = payloadTypeOf(block.getType());
        if (block.getType() != null && !block.getType().isBlank() && payloadType == null) {
            found.add("type_unknown:" + block.getType());
            return found;
        }
        Map<String, Object> payload = block.getPayload() == null ? Map.of() : block.getPayload();
        walk("payload", payload, maxText, found);
        if (payloadType != null) {
            Object typed = null;
            try {
                typed = STRICT.convertValue(payload, payloadType);
            } catch (JacksonException | IllegalArgumentException e) {
                found.add("payload_invalid:" + shorten(e instanceof JacksonException je ? je.getOriginalMessage() : e.getMessage()));
            }
            if (typed != null) {
                for (ConstraintViolation<Object> v : validator.validate(typed)) {
                    found.add("payload_constraint:" + v.getPropertyPath() + ":" + v.getMessage());
                }
            }
        }
        return found;
    }

    private Class<?> payloadTypeOf(String type) {
        if (type == null) {
            return null;
        }
        Map<String, Class<?>> all = new HashMap<>();
        payloads.orderedStream().forEach(p -> all.putAll(p.payloadTypes()));
        return all.get(type);
    }

    private static void guard(String path, String text, int maxText, List<String> found) {
        for (String code : AtlasTextGuard.violations(text, maxText)) {
            found.add("text_" + code + ":" + path);
        }
    }

    private void walk(String path, Object value, int maxText, List<String> found) {
        if (value instanceof String s) {
            guard(path, s, maxText, found);
        } else if (value instanceof Map<?, ?> map) {
            map.forEach((k, v) -> {
                guard(path + ".key", String.valueOf(k), maxText, found);
                walk(path + "." + k, v, maxText, found);
            });
        } else if (value instanceof Collection<?> items) {
            int i = 0;
            for (Object item : items) {
                walk(path + "[" + i++ + "]", item, maxText, found);
            }
        }
    }

    private static String shorten(String message) {
        String text = message == null ? "unreadable" : message.replaceAll("\\s+", " ").strip();
        return text.length() <= 160 ? text : text.substring(0, 160);
    }
}
