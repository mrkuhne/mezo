package io.mrkuhne.mezo.feature.atlas.core.block;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/**
 * Builds an {@link AtlasBlock} from a typed, generated payload object, so no capability writes payload maps by hand.
 * The id is left empty on purpose when the caller has none: the composer numbers the blocks of a response.
 */
public final class AtlasBlocks {

    private static final JsonMapper MAPPER = JsonMapper.builder().build();
    private static final TypeReference<LinkedHashMap<String, Object>> MAP = new TypeReference<>() { };

    private AtlasBlocks() {
    }

    /** A block without evidence or uncertainty (a question, a choice, a confirmation). */
    public static AtlasBlock of(String type, String title, String fallbackText, Object payload) {
        return of(type, title, fallbackText, payload, List.of(), null);
    }

    public static AtlasBlock of(String type, String title, String fallbackText, Object payload,
        Collection<AtlasEvidenceRef> evidence, AtlasUncertainty uncertainty) {
        AtlasBlock block = new AtlasBlock();
        block.setType(type);
        block.setTitle(title == null || title.isBlank() ? null : title);
        block.setFallbackText(fallbackText);
        block.setPayload(payloadMap(payload));
        List<String> refs = new ArrayList<>();
        if (evidence != null) {
            for (AtlasEvidenceRef ref : evidence) {
                if (ref != null && ref.getId() != null && !refs.contains(ref.getId())) {
                    refs.add(ref.getId());
                }
            }
        }
        block.setEvidenceRefs(refs);
        block.setUncertainty(uncertainty);
        return block;
    }

    /** The same block with an id the caller chose (stable ids for cached or diffed content). */
    public static AtlasBlock withId(String id, AtlasBlock block) {
        block.setId(id);
        return block;
    }

    /** The typed payload as the wire map: absent values are left out, never sent as null. */
    public static Map<String, Object> payloadMap(Object payload) {
        if (payload == null) {
            return new LinkedHashMap<>();
        }
        LinkedHashMap<String, Object> raw = MAPPER.convertValue(payload, MAP);
        return withoutNulls(raw);
    }

    @SuppressWarnings("unchecked")
    private static LinkedHashMap<String, Object> withoutNulls(Map<String, Object> source) {
        LinkedHashMap<String, Object> clean = new LinkedHashMap<>();
        source.forEach((key, value) -> {
            if (value instanceof Map<?, ?> nested) {
                clean.put(key, withoutNulls((Map<String, Object>) nested));
            } else if (value instanceof Collection<?> items) {
                List<Object> list = new ArrayList<>();
                for (Object item : items) {
                    if (item instanceof Map<?, ?> nested) {
                        list.add(withoutNulls((Map<String, Object>) nested));
                    } else if (item != null) {
                        list.add(item);
                    }
                }
                clean.put(key, list);
            } else if (value != null) {
                clean.put(key, value);
            }
        });
        return clean;
    }
}
