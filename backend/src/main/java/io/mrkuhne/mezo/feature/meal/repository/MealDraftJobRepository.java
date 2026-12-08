package io.mrkuhne.mezo.feature.meal.repository;

import io.mrkuhne.mezo.feature.meal.entity.MealDraftJobEntity;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface MealDraftJobRepository extends JpaRepository<MealDraftJobEntity, UUID> {

    Optional<MealDraftJobEntity> findByCreatedByAndClientRef(UUID createdBy, UUID clientRef);

    Optional<MealDraftJobEntity> findByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    List<MealDraftJobEntity> findByCreatedByAndStatusAndDeletedFalseOrderByCreatedAtAsc(UUID createdBy, String status);

    /** Pending jobs a crash or redeploy left behind (worker never finished) — re-queued at startup. */
    List<MealDraftJobEntity> findByStatusAndDeletedFalse(String status);

    @Modifying
    @Query("delete from MealDraftJobEntity j where j.createdAt < :before")
    int deleteCreatedBefore(@Param("before") Instant before);
}
