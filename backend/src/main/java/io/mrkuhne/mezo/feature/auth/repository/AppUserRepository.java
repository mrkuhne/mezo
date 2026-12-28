package io.mrkuhne.mezo.feature.auth.repository;

import io.mrkuhne.mezo.feature.auth.entity.AppUserEntity;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.transaction.annotation.Transactional;

public interface AppUserRepository extends JpaRepository<AppUserEntity, UUID> {
    Optional<AppUserEntity> findByEmail(String email);
    boolean existsByEmail(String email);
    boolean existsByRole(AppUserEntity.UserRole role);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("update AppUserEntity u set u.name = :name, u.email = :email where u.id = :id")
    void updateAccount(@Param("id") UUID id, @Param("name") String name, @Param("email") String email);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("update AppUserEntity u set u.language = :language where u.id = :id")
    void updateLanguage(@Param("id") UUID id, @Param("language") String language);

    /** The cron fan-out set (spec L1): ACTIVE and onboarded. Disabled or half-registered accounts get no jobs. */
    List<AppUserEntity> findByStatusAndOnboardedAtIsNotNull(AppUserEntity.UserStatus status);

    boolean existsByIdAndStatusAndOnboardedAtIsNotNull(UUID id, AppUserEntity.UserStatus status);

    /** Cheap presence stamp — called by CurrentUser at most every 5 minutes per user. */
    @Modifying
    @Transactional
    @Query("update AppUserEntity u set u.lastSeenAt = :at where u.id = :id")
    void touchLastSeen(@Param("id") UUID id, @Param("at") Instant at);
}
