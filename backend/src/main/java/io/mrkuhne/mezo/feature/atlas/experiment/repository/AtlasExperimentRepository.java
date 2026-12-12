package io.mrkuhne.mezo.feature.atlas.experiment.repository;

import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentEntity;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AtlasExperimentRepository extends JpaRepository<AtlasExperimentEntity, UUID> {

    /** Ownership gate: a foreign or missing row is the same empty answer (404). */
    Optional<AtlasExperimentEntity> findByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    List<AtlasExperimentEntity> findByCreatedByAndDeletedFalseOrderByStartDateDescCreatedAtDesc(UUID createdBy);

    List<AtlasExperimentEntity> findByCreatedByAndStatusInAndDeletedFalse(UUID createdBy, Collection<String> statuses);

    /** The latest experiments testing one pattern row. */
    List<AtlasExperimentEntity> findByCreatedByAndSourcePatternIdAndDeletedFalseOrderByStartDateDesc(
        UUID createdBy, UUID sourcePatternId);
}
