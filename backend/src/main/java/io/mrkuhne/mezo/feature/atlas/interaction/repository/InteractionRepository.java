package io.mrkuhne.mezo.feature.atlas.interaction.repository;

import io.mrkuhne.mezo.feature.atlas.interaction.entity.InteractionEntity;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface InteractionRepository extends JpaRepository<InteractionEntity, UUID> {

    Optional<InteractionEntity> findByIdAndCreatedByAndExpiresAtGreaterThanAndDeletedFalse(UUID id, UUID createdBy, Instant now);
}
