package io.mrkuhne.mezo.feature.atlas.core.evidence;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** The evidence of one typed answer: ordered by first use, de-duplicated by id (the first reference with an id wins). */
public final class EvidenceBag {

    private final Map<String, AtlasEvidenceRef> byId = new LinkedHashMap<>();

    /** Adds the reference unless its id is already there; returns the id either way. */
    public String add(AtlasEvidenceRef ref) {
        byId.putIfAbsent(ref.getId(), ref);
        return ref.getId();
    }

    public List<AtlasEvidenceRef> all() {
        return new ArrayList<>(byId.values());
    }

    public boolean contains(String id) {
        return id != null && byId.containsKey(id);
    }
}
