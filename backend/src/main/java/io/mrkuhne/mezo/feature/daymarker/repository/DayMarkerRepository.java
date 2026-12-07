package io.mrkuhne.mezo.feature.daymarker.repository;

import io.mrkuhne.mezo.feature.daymarker.entity.DayMarkerEntity;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface DayMarkerRepository extends JpaRepository<DayMarkerEntity, UUID> {

    Optional<DayMarkerEntity> findByCreatedByAndMarkerDateAndKindAndDeletedFalse(UUID createdBy, LocalDate date, String kind);

    List<DayMarkerEntity> findByCreatedByAndMarkerDateBetweenAndDeletedFalseOrderByMarkerDateAscKindAsc(
        UUID createdBy, LocalDate from, LocalDate to);
}
