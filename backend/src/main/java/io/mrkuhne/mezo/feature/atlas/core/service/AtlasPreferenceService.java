package io.mrkuhne.mezo.feature.atlas.core.service;

import io.mrkuhne.mezo.feature.atlas.core.repository.AtlasPreferenceRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.ObjectMapper;

/** Per-owner settings of the Atlas layer (dashboard personalisation, data-use consent). One live row per owner and key. */
@Service
@RequiredArgsConstructor
public class AtlasPreferenceService {

    static final String WRAPPER = "v";
    private static final int MAX_KEY = 60;

    private final AtlasPreferenceRepository repository;
    private final ObjectMapper objectMapper;

    /** The stored value as {@code type}; {@code fallback} when nothing is stored or it cannot be read as that type. */
    @Transactional(readOnly = true)
    public <T> T get(UUID owner, String key, Class<T> type, T fallback) {
        return repository.findByCreatedByAndPrefKeyAndDeletedFalse(owner, key)
            .map(row -> row.getValue() == null ? null : row.getValue().get(WRAPPER))
            .map(raw -> {
                try {
                    return objectMapper.convertValue(raw, type);
                } catch (IllegalArgumentException | JacksonException e) {
                    return null;
                }
            })
            .orElse(fallback);
    }

    /** Replaces the whole value of the key (last write wins). */
    @Transactional
    public void put(UUID owner, String key, Object value) {
        if (key == null || key.isBlank() || key.length() > MAX_KEY || value == null) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("ATLAS_PREFERENCE_INVALID", "key").build(), HttpStatus.BAD_REQUEST);
        }
        try {
            repository.upsert(owner, key, objectMapper.writeValueAsString(Map.of(WRAPPER, value)));
        } catch (JacksonException e) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("ATLAS_PREFERENCE_INVALID", "value").build(), HttpStatus.BAD_REQUEST);
        }
    }
}
