package io.mrkuhne.mezo.feature.atlas.review.repository;

import io.mrkuhne.mezo.feature.atlas.review.entity.ReviewStoryboardEntity;
import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ReviewStoryboardRepository extends JpaRepository<ReviewStoryboardEntity, UUID> {

    Optional<ReviewStoryboardEntity> findByCreatedByAndKindAndPeriodFromAndPeriodToAndDeletedFalse(
        UUID createdBy, String kind, LocalDate periodFrom, LocalDate periodTo);
}
