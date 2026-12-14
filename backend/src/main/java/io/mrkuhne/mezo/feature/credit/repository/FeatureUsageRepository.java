package io.mrkuhne.mezo.feature.credit.repository;

import io.mrkuhne.mezo.feature.credit.entity.CreditFeature;
import io.mrkuhne.mezo.feature.credit.entity.FeatureUsageEntity;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface FeatureUsageRepository extends JpaRepository<FeatureUsageEntity, UUID> {

    Optional<FeatureUsageEntity> findByCreatedByAndFeatureAndPeriodStart(UUID createdBy, CreditFeature feature,
            LocalDate periodStart);

    /** Creates the period's row once; a concurrent creator is a no-op. */
    @Modifying
    @Query(value = "insert into feature_usage (created_by, feature, period_start, used, extra, created_at, updated_at) "
            + "values (:userId, :feature, :periodStart, 0, 0, :now, :now) "
            + "on conflict (created_by, feature, period_start) do nothing", nativeQuery = true)
    void createIfMissing(@Param("userId") UUID userId, @Param("feature") String feature,
            @Param("periodStart") LocalDate periodStart, @Param("now") Instant now);

    /** One more use, but only while {@code total} allows it ({@code total < 0} = unlimited). Returns rows changed. */
    @Modifying
    @Query(value = "update feature_usage set used = used + 1, updated_at = :now where created_by = :userId "
            + "and feature = :feature and period_start = :periodStart and is_deleted = false "
            + "and (:total < 0 or used < :total)", nativeQuery = true)
    int consume(@Param("userId") UUID userId, @Param("feature") String feature,
            @Param("periodStart") LocalDate periodStart, @Param("total") int total, @Param("now") Instant now);
}
