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
}
