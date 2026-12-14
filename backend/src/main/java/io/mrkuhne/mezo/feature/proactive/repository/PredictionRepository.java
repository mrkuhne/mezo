package io.mrkuhne.mezo.feature.proactive.repository;

import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PredictionRepository extends JpaRepository<PredictionEntity, UUID> {

    /**
     * The weekly generation's idempotence probe (n rows per week — existence, not uniqueness). Expert predictions
     * (Szakértők) carry a week_start too but are not the weekly batch, so they never count here.
     */
    boolean existsByCreatedByAndWeekStartAndExpertKeyIsNull(UUID createdBy, LocalDate weekStart);

    /** mezo-r36n9.457: the week already has a number-based weekly prediction (legacy direction rows do not count). */
    boolean existsByCreatedByAndWeekStartAndExpertKeyIsNullAndTargetValueIsNotNull(UUID createdBy, LocalDate weekStart);

    /** mezo-r36n9.457: one week's number-based weekly predictions, in the order they were made. */
    List<PredictionEntity> findByCreatedByAndWeekStartAndExpertKeyIsNullAndTargetValueIsNotNullOrderByGeneratedAtAsc(
            UUID createdBy, LocalDate weekStart);

    /** mezo-r36n9.457: number-based weekly predictions in the given statuses, newest resolution first. */
    List<PredictionEntity> findByCreatedByAndExpertKeyIsNullAndTargetValueIsNotNullAndStatusInOrderByResolvedAtDesc(
            UUID createdBy, java.util.Collection<String> statuses);

    /** Every live prediction of the owner, weekly and expert alike (persistence tests; the GET uses the next one). */
    List<PredictionEntity> findByCreatedByOrderByValidFromDescGeneratedAtDesc(UUID createdBy);

    /** The GET's read: all live weekly predictions (not the experts' — those have their own surface), newest first. */
    List<PredictionEntity> findByCreatedByAndExpertKeyIsNullOrderByValidFromDescGeneratedAtDesc(UUID createdBy);

    /** The legacy validation run's read: pending weekly rows whose window has closed (expert rows are judged elsewhere). */
    List<PredictionEntity> findByCreatedByAndStatusAndValidToBeforeAndExpertKeyIsNull(
            UUID createdBy, String status, LocalDate validTo);

    /** Szakértők: the expert predictions waiting for the judge whose window has closed. */
    List<PredictionEntity> findByCreatedByAndExpertKeyIsNotNullAndStatusAndValidToBefore(
            UUID createdBy, String status, LocalDate validTo);

    /** Szakértők: how many expert predictions are in a status (the „at most 3 pending” guard). */
    long countByCreatedByAndExpertKeyIsNotNullAndStatus(UUID createdBy, String status);

    /** Szakértők: expert predictions generated since an instant (the „one a day” guard, and the „new” card). */
    List<PredictionEntity> findByCreatedByAndExpertKeyIsNotNullAndGeneratedAtGreaterThanEqualOrderByGeneratedAtDesc(
            UUID createdBy, Instant since);

    /** Szakértők: resolved (validated | missed) expert predictions, oldest resolution first — the records and cards. */
    List<PredictionEntity> findByCreatedByAndExpertKeyIsNotNullAndStatusInOrderByResolvedAtAsc(
            UUID createdBy, List<String> statuses);

    /** Szakértők: is any expert prediction still pending? */
    boolean existsByCreatedByAndExpertKeyIsNotNullAndStatus(UUID createdBy, String status);

    /** S2 (mezo-tk88.2): the pattern-detail page's impact list — predictions grounded on one pattern. */
    List<PredictionEntity> findByCreatedByAndSourcePatternIdAndDeletedFalse(UUID createdBy, UUID sourcePatternId);

    /** Weekly review gather (mezo-p2tr): this week's predictions + status lines. */
    List<PredictionEntity> findByCreatedByAndWeekStartAndExpertKeyIsNull(UUID createdBy, LocalDate weekStart);

    /** Karakter round-4 read layer (CharacterMetaReads): window read, bounded above for catch-up honesty. */
    List<PredictionEntity> findByCreatedByAndValidToBetweenAndDeletedFalseAndExpertKeyIsNull(
            UUID createdBy, LocalDate from, LocalDate to);
}
