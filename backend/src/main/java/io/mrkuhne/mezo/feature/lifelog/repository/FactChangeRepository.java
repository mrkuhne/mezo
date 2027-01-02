package io.mrkuhne.mezo.feature.lifelog.repository;

import io.mrkuhne.mezo.feature.lifelog.entity.FactChangeEntity;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.transaction.annotation.Transactional;

public interface FactChangeRepository extends JpaRepository<FactChangeEntity, Long> {

    /** Not "after the last seen id": two saves may commit in the other order than they started. */
    List<FactChangeEntity> findTop1000ByProcessedAtIsNullOrderById();

    @Modifying
    @Transactional
    @Query(value = "update fact_change set processed_at = :at where id in (:ids)", nativeQuery = true)
    int markProcessed(Collection<Long> ids, Instant at);

    /** Whether anything of these kinds that touches the days was logged, edited or deleted after {@code since}. */
    @Query(value = """
        select exists (select 1 from fact_change c
         where c.created_by = :user and c.changed_at > :since and c.fact_type in (:types)
           and c.day_from <= :to and (c.day_to is null or c.day_to >= :from))
        """, nativeQuery = true)
    boolean changedAfter(UUID user, LocalDate from, LocalDate to, Collection<String> types, Instant since);

    /** Keeps the newest entry of each day and type, and everything newer than {@code before}. */
    @Modifying
    @Transactional
    @Query(value = """
        delete from fact_change old using fact_change newer
         where old.processed_at < :before and newer.processed_at is not null
           and newer.created_by = old.created_by and newer.fact_type = old.fact_type
           and newer.day_from is not distinct from old.day_from and newer.day_to is not distinct from old.day_to
           and (newer.changed_at, newer.id) > (old.changed_at, old.id)
        """, nativeQuery = true)
    int compactBefore(Instant before);

    /**
     * When each kind of each day changed last, and how often: a save that started earlier may become visible later, and
     * then only the count moves. A change without a day (a new weekly slot, a new goal) belongs to every day.
     */
    @Query(value = """
        select cast(d.day as date) as day, c.fact_type as kind, max(c.changed_at) as changed_at, count(*) as changes
          from generate_series(cast(:from as timestamp), cast(:to as timestamp), interval '1 day') d(day)
          join fact_change c on c.created_by = :user
               and (c.day_from is null
                    or c.day_from <= cast(d.day as date) and (c.day_to is null or c.day_to >= cast(d.day as date)))
         where c.day_from is null or (c.day_from <= :to and (c.day_to is null or c.day_to >= :from))
         group by d.day, c.fact_type
        """, nativeQuery = true)
    List<ChangedDay> changedDays(UUID user, LocalDate from, LocalDate to);

    interface ChangedDay {
        LocalDate getDay();
        String getKind();
        Instant getChangedAt();
        long getChanges();
    }
}
