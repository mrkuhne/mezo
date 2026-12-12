package io.mrkuhne.mezo.feature.atlas.core.repository;

import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasEventEntity;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface AtlasEventRepository extends JpaRepository<AtlasEventEntity, UUID> {

    Optional<AtlasEventEntity> findByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    List<AtlasEventEntity> findByCreatedByAndOccurredAtGreaterThanAndDeletedFalseOrderByOccurredAtAscIdAsc(
        UUID createdBy, Instant after, Pageable page);

    List<AtlasEventEntity> findByCreatedByAndOccurredAtGreaterThanEqualAndOccurredAtLessThanAndDeletedFalseOrderByOccurredAtAscIdAsc(
        UUID createdBy, Instant from, Instant to);

    List<AtlasEventEntity> findByCreatedByAndTypeInAndOccurredAtGreaterThanEqualAndOccurredAtLessThanAndDeletedFalseOrderByOccurredAtAscIdAsc(
        UUID createdBy, Collection<String> types, Instant from, Instant to);

    /** One statement: two writers of the same key end in one live row, the second gets 0 (never a unique-key error). */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query(value = """
        insert into atlas_event (id, created_by, type, object_kind, object_id, occurred_at, payload, dedupe_key)
        values (:id, :createdBy, :type, :objectKind, :objectId, :occurredAt, cast(:payload as jsonb), :dedupeKey)
        on conflict (created_by, dedupe_key) where is_deleted = false do nothing
        """, nativeQuery = true)
    int insertIfAbsent(@Param("id") UUID id, @Param("createdBy") UUID createdBy, @Param("type") String type,
                       @Param("objectKind") String objectKind, @Param("objectId") UUID objectId,
                       @Param("occurredAt") Instant occurredAt, @Param("payload") String payload,
                       @Param("dedupeKey") String dedupeKey);
}
