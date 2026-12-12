package io.mrkuhne.mezo.feature.atlas.core.service;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * What the owner lets Atlas read, per data domain (preference key {@code data_use}). Everything is allowed until he
 * switches a domain off. A caller asks {@link #allowed} before it reads a domain into a model prompt or a block.
 */
@Service
@RequiredArgsConstructor
public class AtlasDataUseService {

    public static final String KEY = "data_use";

    /** The domains, in the order {@link #all} reports them. */
    public static final List<String> DOMAINS = List.of(
        "sleep", "recovery", "training", "nutrition", "body", "mood", "habits", "journal", "memory", "people", "documents");

    private final AtlasPreferenceService preferences;

    /** Fails closed: an unknown domain is not allowed. */
    public boolean allowed(UUID owner, String domain) {
        return DOMAINS.contains(domain) && Boolean.TRUE.equals(all(owner).get(domain));
    }

    /** Every domain with its current flag (true when never changed). */
    @SuppressWarnings("unchecked")
    public Map<String, Boolean> all(UUID owner) {
        Map<String, Object> stored = preferences.get(owner, KEY, Map.class, Map.of());
        Map<String, Boolean> all = new LinkedHashMap<>();
        for (String domain : DOMAINS) {
            all.put(domain, !Boolean.FALSE.equals(stored.get(domain)));
        }
        return all;
    }

    /** Changes only the named domains; an unknown domain rejects the whole request (400). */
    @Transactional
    public void set(UUID owner, Map<String, Boolean> changes) {
        if (changes == null) {
            return;
        }
        for (Map.Entry<String, Boolean> change : changes.entrySet()) {
            if (!DOMAINS.contains(change.getKey()) || change.getValue() == null) {
                throw new SystemRuntimeErrorException(
                    SystemMessage.field("ATLAS_DATA_USE_DOMAIN_UNKNOWN", String.valueOf(change.getKey())).build(), HttpStatus.BAD_REQUEST);
            }
        }
        Map<String, Boolean> merged = all(owner);
        merged.putAll(changes);
        preferences.put(owner, KEY, merged);
    }
}
