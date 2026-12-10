package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.entity.ChatPhotoUploadEntity;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** mezo-r36n9.329: which stored images were uploaded through the chat. */
public interface ChatPhotoUploadRepository extends JpaRepository<ChatPhotoUploadEntity, UUID> {

    boolean existsByImageIdAndCreatedBy(UUID imageId, UUID createdBy);

    @Query("select u.imageId from ChatPhotoUploadEntity u where u.createdBy = :userId and u.imageId in :ids")
    List<UUID> findTagged(@Param("userId") UUID userId, @Param("ids") Collection<UUID> ids);

    /** jsonb_exists, not the `?` operator: a bare `?` is a JDBC placeholder. */
    @Query(value = "select exists (select 1 from ai_message m where m.created_by = :userId "
            + "and m.photo_ids is not null and jsonb_exists(m.photo_ids, cast(:imageId as text)))", nativeQuery = true)
    boolean isReferenced(@Param("userId") UUID userId, @Param("imageId") UUID imageId);
}
