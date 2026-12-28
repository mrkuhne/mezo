package io.mrkuhne.mezo.feature.appnotification.repository;

import io.mrkuhne.mezo.feature.appnotification.entity.AppNotificationEntity;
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

public interface AppNotificationRepository extends JpaRepository<AppNotificationEntity, UUID> {

    List<AppNotificationEntity> findByCreatedByAndDeletedFalseOrderByOccurredAtDesc(
            UUID createdBy, Pageable pageable);

    List<AppNotificationEntity> findByCreatedByAndReadAtIsNullAndDeletedFalse(UUID createdBy);

    Optional<AppNotificationEntity> findByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    boolean existsByCreatedByAndDedupKeyAndDeletedFalse(UUID createdBy, String dedupKey);

    /** Slice F3's push-anchor read: today's events for one owner. */
    List<AppNotificationEntity> findByCreatedByAndOccurredAtBetweenAndDeletedFalse(
            UUID createdBy, Instant from, Instant to);

    /** The owner's messages that quote something ({@code „…”}). */
    @Query("select n from AppNotificationEntity n where n.createdBy = :owner and n.body like '%„%'")
    List<AppNotificationEntity> findQuoting(@Param("owner") UUID owner);

    /** Native on purpose: a forget leaves no soft-deleted copy (see {@code AppNotificationForgetter}). */
    @Modifying(flushAutomatically = true)
    @Query(value = "delete from app_notification where created_by = :owner and ref_id in (:refIds)", nativeQuery = true)
    int hardDeleteByRefIds(@Param("owner") UUID owner, @Param("refIds") Collection<UUID> refIds);

    /** As {@link #hardDeleteByRefIds}, by row id. */
    @Modifying(flushAutomatically = true)
    @Query(value = "delete from app_notification where created_by = :owner and id in (:ids)", nativeQuery = true)
    int hardDeleteByIds(@Param("owner") UUID owner, @Param("ids") Collection<UUID> ids);
}
