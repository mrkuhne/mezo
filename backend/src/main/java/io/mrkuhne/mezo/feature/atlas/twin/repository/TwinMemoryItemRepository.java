package io.mrkuhne.mezo.feature.atlas.twin.repository;

import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Read-only view of the memory projection for the twin: the newest source heads (chunk 0) of every state. */
public interface TwinMemoryItemRepository extends JpaRepository<MemoryItemEntity, UUID> {

    @Query("select i from MemoryItemEntity i where i.createdBy = :owner and i.chunkIndex = 0 order by i.occurredOn desc, i.createdAt desc")
    List<MemoryItemEntity> newestHeads(@Param("owner") UUID owner, Pageable page);
}
