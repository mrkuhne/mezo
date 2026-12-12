package io.mrkuhne.mezo.feature.atlas.core.service;

import io.mrkuhne.mezo.feature.atlas.core.config.AtlasProperties;
import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasEventEntity;
import io.mrkuhne.mezo.feature.atlas.core.repository.AtlasEventRepository;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.ObjectMapper;

/** The semantic event log: written by the existing after-commit events and by the atlas services, read by the client and the dashboard. */
@Service
@RequiredArgsConstructor
public class AtlasEventService {

    public static final String WORKOUT_FINISHED = "workout_finished";
    public static final String CHECKIN_SAVED = "checkin_saved";
    public static final String DISCOVERY_NEW = "discovery_new";
    public static final String EXPERIMENT_STARTED = "experiment_started";
    public static final String EXPERIMENT_CLOSED = "experiment_closed";
    public static final String REVIEW_READY = "review_ready";
    public static final String IMPORT_CONFIRMED = "import_confirmed";
    public static final String PLAN_EXECUTED = "plan_executed";

    private static final int MAX_TYPE = 40;
    private static final int MAX_KEY = 160;

    private final AtlasEventRepository repository;
    private final AtlasProperties properties;
    private final OwnerToday ownerToday;
    private final ObjectMapper objectMapper;

    /** Idempotent on {@code dedupeKey}: the id of the new row, or empty when the key is already there. */
    @Transactional
    public Optional<UUID> record(UUID owner, String type, String objectKind, UUID objectId, Instant occurredAt,
                                 Map<String, Object> payload, String dedupeKey) {
        if (type == null || type.isBlank() || type.length() > MAX_TYPE) {
            throw invalid("type");
        }
        if (dedupeKey == null || dedupeKey.isBlank() || dedupeKey.length() > MAX_KEY) {
            throw invalid("dedupeKey");
        }
        UUID id = UUID.randomUUID();
        int written = repository.insertIfAbsent(id, owner, type, objectKind, objectId,
            occurredAt != null ? occurredAt : ownerToday.now(), toJson(payload), dedupeKey);
        return written > 0 ? Optional.of(id) : Optional.empty();
    }

    /** Events strictly after {@code after} (the beginning when null), oldest first, at most {@code limit} and never above {@code events.max-page}. */
    @Transactional(readOnly = true)
    public List<AtlasEventEntity> since(UUID owner, Instant after, int limit) {
        int size = Math.max(1, Math.min(limit, properties.events().maxPage()));
        return repository.findByCreatedByAndOccurredAtGreaterThanAndDeletedFalseOrderByOccurredAtAscIdAsc(
            owner, after != null ? after : Instant.EPOCH, PageRequest.of(0, size));
    }

    /** Events of the given types (all when empty or null) from {@code from} inclusive to {@code to} exclusive, oldest first. */
    @Transactional(readOnly = true)
    public List<AtlasEventEntity> recent(UUID owner, Set<String> types, Instant from, Instant to) {
        if (types == null || types.isEmpty()) {
            return repository.findByCreatedByAndOccurredAtGreaterThanEqualAndOccurredAtLessThanAndDeletedFalseOrderByOccurredAtAscIdAsc(
                owner, from, to);
        }
        return repository.findByCreatedByAndTypeInAndOccurredAtGreaterThanEqualAndOccurredAtLessThanAndDeletedFalseOrderByOccurredAtAscIdAsc(
            owner, types, from, to);
    }

    /** A foreign or missing id is a 404; marking twice keeps the first time. */
    @Transactional
    public void markSeen(UUID owner, UUID id) {
        AtlasEventEntity event = repository.findByIdAndCreatedByAndDeletedFalse(id, owner)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("ATLAS_EVENT_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        if (event.getSeenAt() == null) {
            event.setSeenAt(ownerToday.now());
            repository.save(event);
        }
    }

    private String toJson(Map<String, Object> payload) {
        if (payload == null || payload.isEmpty()) {
            return null;
        }
        try {
            return objectMapper.writeValueAsString(payload);
        } catch (JacksonException e) {
            throw invalid("payload");
        }
    }

    private static SystemRuntimeErrorException invalid(String field) {
        return new SystemRuntimeErrorException(
            SystemMessage.field("VALIDATION_INVALID_VALUE", field).build(), HttpStatus.BAD_REQUEST);
    }
}
