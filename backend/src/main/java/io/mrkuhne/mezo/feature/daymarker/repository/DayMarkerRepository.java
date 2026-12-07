package io.mrkuhne.mezo.feature.daymarker.repository;

import io.mrkuhne.mezo.feature.daymarker.entity.DayMarkerEntity;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface DayMarkerRepository extends JpaRepository<DayMarkerEntity, UUID> {

    Optional<DayMarkerEntity> findByCreatedByAndMarkerDateAndKindAndDeletedFalse(UUID createdBy, LocalDate date, String kind);

    List<DayMarkerEntity> findByCreatedByAndMarkerDateBetweenAndDeletedFalseOrderByMarkerDateAscKindAsc(
        UUID createdBy, LocalDate from, LocalDate to);

    /**
     * The whole count of one user's day/kind in one statement: two first writes at the same moment end in one live row
     * (the partial unique index is the conflict target), never in a unique-key error.
     */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query(value = """
        insert into day_marker (created_by, marker_date, kind, count)
        values (:createdBy, :date, :kind, :count)
        on conflict (created_by, marker_date, kind) where is_deleted = false
        do update set count = excluded.count, updated_at = now()
        """, nativeQuery = true)
    void upsert(@Param("createdBy") UUID createdBy, @Param("date") LocalDate date, @Param("kind") String kind,
                @Param("count") int count);
}
