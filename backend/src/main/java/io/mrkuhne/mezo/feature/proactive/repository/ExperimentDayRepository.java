package io.mrkuhne.mezo.feature.proactive.repository;

import io.mrkuhne.mezo.feature.proactive.entity.ExperimentDayEntity;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ExperimentDayRepository extends JpaRepository<ExperimentDayEntity, UUID> {

    List<ExperimentDayEntity> findByExperimentIdOrderByDay(UUID experimentId);

    List<ExperimentDayEntity> findByCreatedByAndDayBetweenAndDeletedFalseOrderByDayAsc(
        UUID createdBy, LocalDate from, LocalDate to);

    Optional<ExperimentDayEntity> findByExperimentIdAndDay(UUID experimentId, LocalDate day);
}
