package io.mrkuhne.mezo.feature.atlas.experiment.repository;

import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentDayEntity;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AtlasExperimentDayRepository extends JpaRepository<AtlasExperimentDayEntity, UUID> {

    List<AtlasExperimentDayEntity> findByExperimentIdAndCreatedByAndDeletedFalseOrderByDay(UUID experimentId, UUID createdBy);

    Optional<AtlasExperimentDayEntity> findByExperimentIdAndDayAndCreatedByAndDeletedFalse(
        UUID experimentId, LocalDate day, UUID createdBy);
}
