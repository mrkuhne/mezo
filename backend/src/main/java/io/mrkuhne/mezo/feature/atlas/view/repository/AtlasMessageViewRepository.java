package io.mrkuhne.mezo.feature.atlas.view.repository;

import io.mrkuhne.mezo.feature.atlas.view.entity.AtlasMessageViewEntity;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AtlasMessageViewRepository extends JpaRepository<AtlasMessageViewEntity, UUID> {

    List<AtlasMessageViewEntity> findByCreatedByAndMessageIdIn(UUID owner, Collection<UUID> messageIds);
}
