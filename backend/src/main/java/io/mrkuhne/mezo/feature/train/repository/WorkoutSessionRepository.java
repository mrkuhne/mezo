package io.mrkuhne.mezo.feature.train.repository;

import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * Repository for {@link WorkoutSessionEntity}. Extends {@link JpaRepository} directly rather than
 * the house {@code OwnedRepository}, whose {@code findAllOwned} JPQL orders by a {@code date} field
 * sessions only optionally carry; sessions are ordered within a mesocycle by {@code orderIndex}.
 */
public interface WorkoutSessionRepository extends JpaRepository<WorkoutSessionEntity, UUID> {

    List<WorkoutSessionEntity> findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(
        UUID createdBy, Collection<UUID> mesocycleIds);

    /** That day's session INSTANCES, oldest first (mezo-06o0.13) — the people sweep reads their
     *  {@code note}/{@code closingNote} free text. Templates carry a null {@code date}, so a
     *  date-equality finder excludes them without a second predicate, and {@code @SQLRestriction}
     *  keeps soft-deleted rows out. */
    List<WorkoutSessionEntity> findByCreatedByAndDateOrderByCreatedAtAsc(UUID createdBy, LocalDate date);

    /** True when the run has any workout instance (a logged session of any status). */
    boolean existsByCreatedByAndMesocycleIdAndTemplateSessionIdIsNotNull(UUID createdBy, UUID mesocycleId);

    /** Does this run alternate an A and a B week (mezo-r36n9.593)? Only template days carry a letter. */
    boolean existsByCreatedByAndMesocycleIdAndWeekVariantIsNotNull(UUID createdBy, UUID mesocycleId);

    /** The instance a Boop as-planned booking made for this client ref (mezo-r36n9.161), if any. */
    Optional<WorkoutSessionEntity> findByCreatedByAndClientRef(UUID createdBy, UUID clientRef);

    /** Is a workout of this template day running (an {@code active} instance)? Guards structural day saves. */
    boolean existsByCreatedByAndTemplateSessionIdAndStatus(UUID createdBy, UUID templateSessionId, String status);

    /** Has any workout of this template been started (an instance of any status)? */
    boolean existsByCreatedByAndTemplateSessionId(UUID createdBy, UUID templateSessionId);

    /** A workout instance of the run in the given status (e.g. a running one: {@code active}) — mezo-r36n9.288.28. */
    boolean existsByCreatedByAndMesocycleIdAndStatusAndTemplateSessionIdIsNotNull(UUID createdBy, UUID mesocycleId,
        String status);

    Optional<WorkoutSessionEntity> findFirstByCreatedByAndTemplateSessionIdAndStatusOrderByDateDescCreatedAtDesc(
        UUID createdBy, UUID templateSessionId, String status);

    /**
     * The owner's latest INSTANCE (templateSessionId set) of a given template session on a given
     * day — the challenge gather step's anchor for "did this session happen today". Status-agnostic;
     * newest wins on {@code createdAt} when a day carries more than one instance of the template.
     */
    Optional<WorkoutSessionEntity> findFirstByCreatedByAndTemplateSessionIdAndDateOrderByCreatedAtDesc(
        UUID createdBy, UUID templateSessionId, LocalDate date);

    /**
     * Distinct dates of the owner's gym workout INSTANCES (templateSessionId not null) within
     * [from, to] with status 'completed' — the "gym done that day" signal driving the Mai
     * done-state. Done = EXPLICITLY FINISHED (spec 2026-07-15): a started-but-unclosed
     * instance (any number of logged sets) is NOT done; the lazy auto-close settles stale ones.
     * Origin-agnostic (both meso and custom/saját instances count) — this is the REAL-LOAD
     * signal (habit "training_done_today", the gym facts the AI reads, the proactive
     * volume-trend window); the plan-adherence variant that excludes custom is
     * {@link #findMesoDoneInstanceDates} (mezo-ws2x).
     */
    @Query("""
        SELECT DISTINCT s.date FROM WorkoutSessionEntity s
        WHERE s.createdBy = :createdBy
          AND s.templateSessionId IS NOT NULL
          AND s.date BETWEEN :from AND :to
          AND s.status = 'completed'
        """)
    List<LocalDate> findDoneInstanceDates(
        @Param("createdBy") UUID createdBy, @Param("from") LocalDate from, @Param("to") LocalDate to);

    /**
     * Plan-adherence variant of {@link #findDoneInstanceDates}: same query, but MESO-ONLY
     * (mezo-ws2x D5) — custom (saját) instances are repeatable any time and never tick these
     * weekly done dates, however many times they're completed. Drives the weekly ✓ marks
     * ({@code WorkoutTodayResponse.weekDoneDates}), quest evaluation, and the discipline signal
     * (training commitment) — everywhere "did the PLANNED day happen this week" matters.
     */
    @Query("""
        SELECT DISTINCT s.date FROM WorkoutSessionEntity s
        WHERE s.createdBy = :createdBy
          AND s.templateSessionId IS NOT NULL
          AND s.origin = 'meso'
          AND s.date BETWEEN :from AND :to
          AND s.status = 'completed'
        """)
    List<LocalDate> findMesoDoneInstanceDates(
        @Param("createdBy") UUID createdBy, @Param("from") LocalDate from, @Param("to") LocalDate to);

    /**
     * The owner's COMPLETED gym workout instances within [from, to] —
     * {@link #findDoneInstanceDates} returning the entities instead of dates (companion
     * get_training_log scope=gym + Insights listWorkouts). Same completed-only semantics.
     */
    @Query("""
        SELECT s FROM WorkoutSessionEntity s
        WHERE s.createdBy = :createdBy
          AND s.templateSessionId IS NOT NULL
          AND s.date BETWEEN :from AND :to
          AND s.status = 'completed'
        ORDER BY s.date ASC
        """)
    List<WorkoutSessionEntity> findDoneInstancesBetween(
        @Param("createdBy") UUID createdBy, @Param("from") LocalDate from, @Param("to") LocalDate to);

    /** The owner's ACTIVE instances dated strictly before a day — the lazy auto-close scan set. */
    List<WorkoutSessionEntity> findByCreatedByAndStatusAndDateBeforeAndTemplateSessionIdIsNotNull(
        UUID createdBy, String status, LocalDate date);

    /**
     * The owner's open instance regardless of template day (cross-day start, mezo-p7rp) — day
     * resolution's first branch: an open workout always wins, so a deep link to another day
     * while one runs resumes the running one. After the lazy auto-close only a today-dated
     * instance can be 'active', and D6 allows at most one; newest wins defensively.
     */
    Optional<WorkoutSessionEntity> findFirstByCreatedByAndStatusAndTemplateSessionIdIsNotNullOrderByDateDescCreatedAtDesc(
        UUID createdBy, String status);

    /**
     * A template day's most recent instance in a given status within [from, to] — the week-scoped
     * {@code completedWorkout} (cross-day start, mezo-p7rp): a template day completed ANY day of
     * the current Mon–Sun week reviews instead of restarting (D5).
     */
    Optional<WorkoutSessionEntity> findFirstByCreatedByAndTemplateSessionIdAndStatusAndDateBetweenOrderByDateDescCreatedAtDesc(
        UUID createdBy, UUID templateSessionId, String status, LocalDate from, LocalDate to);

    /**
     * The COMPLETED meso-origin INSTANCES of ONE run inside its close window (mezo-meyc.2) — the
     * close report's adherence/strength input. Scoped to the run itself (not just its dates), so a
     * parallel custom (saját) workout or another run's instance can never inflate the numbers;
     * the date bound is the run's {@code [startDate, closedAt]} window (closedAt falling back to
     * {@code endDate} for a legacy archived run with no close timestamp).
     */
    @Query("""
        SELECT s FROM WorkoutSessionEntity s
        WHERE s.createdBy = :createdBy
          AND s.mesocycleId = :mesoId
          AND s.templateSessionId IS NOT NULL
          AND s.origin = 'meso'
          AND s.status = 'completed'
          AND s.date IS NOT NULL
          AND s.date BETWEEN :from AND :to
        ORDER BY s.date ASC, s.createdAt ASC
        """)
    List<WorkoutSessionEntity> findCompletedMesoInstancesInWindow(
        @Param("createdBy") UUID createdBy, @Param("mesoId") UUID mesoId,
        @Param("from") LocalDate from, @Param("to") LocalDate to);

    /** The owner's CUSTOM (saját) workout templates, oldest first (mezo-ws2x). */
    List<WorkoutSessionEntity> findByCreatedByAndOriginAndTemplateSessionIdIsNullOrderByCreatedAtAsc(
        UUID createdBy, String origin);

    /** The template's block even when the template is soft-deleted (native: the entity's restriction hides it). */
    @Query(value = "SELECT mesocycle_id FROM workout_session WHERE id = :id AND created_by = :owner",
        nativeQuery = true)
    Optional<UUID> findMesocycleIdIncludingDeleted(@Param("id") UUID id, @Param("owner") UUID owner);

    /** The newest completed instance of these template days before a day — the movement page's comparison (mezo-r36n9.326). */
    Optional<WorkoutSessionEntity> findFirstByCreatedByAndTemplateSessionIdInAndStatusAndDateBeforeOrderByDateDescCreatedAtDesc(
        UUID createdBy, Collection<UUID> templateSessionIds, String status, LocalDate date);

    /** The newest completed instance of the same workout type in a window — the comparison's fallback (mezo-r36n9.326). */
    Optional<WorkoutSessionEntity> findFirstByCreatedByAndTypeAndStatusAndDateBetweenAndTemplateSessionIdIsNotNullOrderByDateDescCreatedAtDesc(
        UUID createdBy, String type, String status, LocalDate from, LocalDate to);
}
