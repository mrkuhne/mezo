package io.mrkuhne.mezo.feature.atlas.core.repository;

import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasPreferenceEntity;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface AtlasPreferenceRepository extends JpaRepository<AtlasPreferenceEntity, UUID> {

    Optional<AtlasPreferenceEntity> findByCreatedByAndPrefKeyAndDeletedFalse(UUID createdBy, String prefKey);

    /** The whole value of one key in one statement (the partial unique index is the conflict target). */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query(value = """
        insert into atlas_preference (created_by, pref_key, value)
        values (:createdBy, :key, cast(:value as jsonb))
        on conflict (created_by, pref_key) where is_deleted = false
        do update set value = excluded.value, updated_at = now()
        """, nativeQuery = true)
    void upsert(@Param("createdBy") UUID createdBy, @Param("key") String key, @Param("value") String value);
}
