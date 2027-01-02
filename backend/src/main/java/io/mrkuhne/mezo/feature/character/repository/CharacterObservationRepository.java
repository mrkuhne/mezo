package io.mrkuhne.mezo.feature.character.repository;

import io.mrkuhne.mezo.feature.character.entity.CharacterObservationEntity;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CharacterObservationRepository extends JpaRepository<CharacterObservationEntity, UUID> {
    /** Unprocessed evidence of the fresh window {@code from..through}, NEWEST first (mezo-r36n9.344):
     *  oldest-first with no lower bound left the council a month behind its own observations. */
    @org.springframework.data.jpa.repository.Query(value = """
            select * from character_observation
            where created_by = :owner and is_deleted = false and day between :from and :through
              and consumed_by_conference_id is null
              and not (coalesce(signals, '{}'::jsonb) @> cast('{"signals":[{"detectorKey":"contextual-reply"}]}' as jsonb))
            order by day desc, salience desc, created_at asc, id asc
            """, nativeQuery = true)
    List<CharacterObservationEntity> findPending(UUID owner, LocalDate from, LocalDate through, Pageable pageable);

    /** Reply evidence remains available to conferences, but does not become a user-authored post.
     * Filter BEFORE pagination so a busy thread cannot crowd its source out of the feed. */
    @org.springframework.data.jpa.repository.Query(value = """
            select * from character_observation
            where created_by = :owner and is_deleted = false
              and not (signals @> cast('{"signals":[{"detectorKey":"contextual-reply"}]}' as jsonb))
            order by day desc, created_at desc
            """, nativeQuery = true)
    List<CharacterObservationEntity> findFeed(UUID owner, Pageable pageable);

    /** What was noticed between the two days, the weightiest first; an echo of his own reply is not one. */
    @org.springframework.data.jpa.repository.Query(value = """
            select * from character_observation
            where created_by = :owner and is_deleted = false and day between :from and :to
              and not (coalesce(signals, '{}'::jsonb) @> cast('{"signals":[{"detectorKey":"contextual-reply"}]}' as jsonb))
            order by salience desc, day desc, created_at desc, id
            """, nativeQuery = true)
    List<CharacterObservationEntity> findWeightiest(UUID owner, LocalDate from, LocalDate to);


    java.util.Optional<CharacterObservationEntity> findByIdAndCreatedBy(UUID id, UUID owner);


    List<CharacterObservationEntity> findByCreatedByOrderByDayDescCreatedAtDesc(UUID createdBy, Pageable pageable);

    List<CharacterObservationEntity> findByCreatedByAndDay(UUID createdBy, LocalDate day);

    /** The week's not-yet-consumed observations, oldest first (Karakter spec §6, mezo-1gim.5). */
    List<CharacterObservationEntity> findByCreatedByAndDayBetweenAndConsumedByConferenceIdIsNullOrderByDayAscCreatedAtAsc(
            UUID createdBy, LocalDate from, LocalDate to);

    /** Run-detail resolution for a NIGHTLY row (Gépterem, mezo-1gim.14): every observation
     *  recorded for that owned day, regardless of consumption state.
     *
     *  <p>Excludes {@code expertKey} rows equal to the given key — used to keep Daniel's own
     *  feedback observations (see {@code CharacterFeedbackService#USER_EXPERT_KEY}) out of the
     *  NIGHTLY run detail, since they share the same {@code day} as that night's pipeline output
     *  but were never produced by it (final review, mezo-1gim.14, M5). */
    List<CharacterObservationEntity> findByCreatedByAndDayAndExpertKeyNotOrderByCreatedAtAsc(
            UUID createdBy, LocalDate day, String excludedExpertKey);

    /** Run-detail resolution for a WEEKLY/MONTHLY/BOOTSTRAP row (Gépterem, mezo-1gim.14): the
     *  observations that specific conference consumed. */
    List<CharacterObservationEntity> findByCreatedByAndConsumedByConferenceIdOrderByDayAscCreatedAtAsc(
            UUID createdBy, UUID consumedByConferenceId);
}
