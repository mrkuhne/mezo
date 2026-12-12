package io.mrkuhne.mezo.feature.season.repository;

import io.mrkuhne.mezo.feature.season.entity.SeasonMenuMealEntity;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SeasonMenuMealRepository extends JpaRepository<SeasonMenuMealEntity, UUID> {

    List<SeasonMenuMealEntity> findByWeekIdOrderByMealDateAscIdAsc(UUID weekId);

    List<SeasonMenuMealEntity> findByWeekIdAndMealDate(UUID weekId, LocalDate date);

    /** Brings back the soft-deleted meals of a week (an approval taken back). */
    @Modifying(flushAutomatically = true, clearAutomatically = false)
    @Query(value = "update season_menu_meal set is_deleted = false where id in (:ids) and week_id = :weekId", nativeQuery = true)
    void restore(@Param("ids") Collection<UUID> ids, @Param("weekId") UUID weekId);

    Optional<SeasonMenuMealEntity> findByIdAndCreatedBy(UUID id, UUID owner);
}
