package io.mrkuhne.mezo.feature.train.repository;

import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

/**
 * Repository for {@link SportSessionEntity}. Extends {@link JpaRepository} directly rather than the
 * house {@code OwnedRepository}: this entity does carry a {@code date}, but {@code findAllOwned}
 * orders it ascending whereas the Train API surfaces sport sessions newest-first, so we declare an
 * explicit date-descending finder instead.
 */
public interface SportSessionRepository extends JpaRepository<SportSessionEntity, UUID> {

    List<SportSessionEntity> findByCreatedByAndDeletedFalseOrderByDateDesc(UUID createdBy);

    /** One owned live session — the Napló correct / delete (mezo-r36n9.205). */
    Optional<SportSessionEntity> findByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    /** Sessions on/after {@code from} — the companion snapshot's last-N-days digest. */
    List<SportSessionEntity> findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(
        UUID createdBy, LocalDate from);

    /** Sessions in the inclusive {@code from..to} window — the Sport Napló trend range read. */
    List<SportSessionEntity> findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(
        UUID createdBy, LocalDate from, LocalDate to);

    /** Sessions on/before {@code to} — the range read with only an upper bound given. */
    List<SportSessionEntity> findByCreatedByAndDeletedFalseAndDateLessThanEqualOrderByDateDesc(
        UUID createdBy, LocalDate to);

    /** That day's logged sport sessions, earliest first — the meal scorer's sport windows. */
    List<SportSessionEntity> findByCreatedByAndDeletedFalseAndDateOrderByTimeAsc(
        UUID createdBy, LocalDate date);

    /** Live rows still missing kcal with a real duration — the net-model migration catch-up (mezo-32m82). */
    List<SportSessionEntity> findByDeletedFalseAndKcalIsNullAndDurationMinGreaterThan(int minutes);

    /** The row an earlier request with this ref stored, a soft-deleted one too (native: no SQLRestriction). */
    @org.springframework.data.jpa.repository.Query(value =
        "select * from sport_session where created_by = :createdBy and client_ref = :clientRef", nativeQuery = true)
    java.util.Optional<SportSessionEntity> findByClientRefIncludingDeleted(
        @org.springframework.data.repository.query.Param("createdBy") UUID createdBy,
        @org.springframework.data.repository.query.Param("clientRef") UUID clientRef);

    /**
     * Race-safe insert of the bare row for a ref; the caller fills in the rest in the same transaction. A concurrent
     * repeat waits here for the first one and gets 0.
     */
    @org.springframework.data.jpa.repository.Modifying(flushAutomatically = true)
    @org.springframework.data.jpa.repository.Query(value = """
        insert into sport_session (created_by, date, client_ref) values (:createdBy, :date, :clientRef)
        on conflict (created_by, client_ref) where client_ref is not null do nothing
        """, nativeQuery = true)
    int insertIfClientRefAbsent(
        @org.springframework.data.repository.query.Param("createdBy") UUID createdBy,
        @org.springframework.data.repository.query.Param("date") LocalDate date,
        @org.springframework.data.repository.query.Param("clientRef") UUID clientRef);

    /** Takes a soft delete back (a chat card's undo, mezo-r36n9.417). */
    @org.springframework.data.jpa.repository.Modifying(flushAutomatically = true)
    @org.springframework.data.jpa.repository.Query(
        value = "update sport_session set is_deleted = false where id = :id and created_by = :owner", nativeQuery = true)
    int restore(@org.springframework.data.repository.query.Param("id") UUID id,
                @org.springframework.data.repository.query.Param("owner") UUID owner);
}
