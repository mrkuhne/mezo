package io.mrkuhne.mezo.feature.people.repository;

import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import jakarta.persistence.LockModeType;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** S3 (mezo-d6ivw.3) — person_fact olvasók; a dedupe/vétó a NEM törölt (aktív + visszavont) sorokon fut. */
public interface PersonFactRepository extends JpaRepository<PersonFactEntity, UUID> {

    /** MINDEN nem törölt sor (aktív + visszavont) — a dedupe/vétó-ellenőrzés bemenete. */
    List<PersonFactEntity> findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(
        UUID createdBy, UUID personId);

    /** mezo-r36n9.485.24: every non-deleted fact of the owner (active and taken back). */
    List<PersonFactEntity> findByCreatedByAndDeletedFalse(UUID createdBy);

    /** A chip-fetch: egy forrás (pl. egy chat-forduló) aktív tényei. */
    List<PersonFactEntity> findByCreatedByAndSourceRefKindAndSourceRefIdAndActiveTrueAndDeletedFalseOrderByCreatedAtAsc(
        UUID createdBy, String sourceRefKind, String sourceRefId);

    /** A snapshot-blokk: az aktív kör bekapcsolt tényei. */
    List<PersonFactEntity> findByCreatedByAndPersonIdInAndActiveTrueAndIncludeInPromptTrueAndDeletedFalseOrderByCreatedAtDesc(
        UUID createdBy, Collection<UUID> personIds);

    /** mezo-d6ivw.13: a fact by id alone (the „Rólam is" endpoint knows no person id). */
    Optional<PersonFactEntity> findByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    Optional<PersonFactEntity> findByIdAndCreatedByAndPersonIdAndDeletedFalse(
        UUID id, UUID createdBy, UUID personId);

    /** mezo-r36n9.485.52: the same row, locked until the transaction ends. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select f from PersonFactEntity f where f.id = :id and f.createdBy = :createdBy and f.personId = :personId "
        + "and f.deleted = false")
    Optional<PersonFactEntity> lockOwned(@Param("id") UUID id, @Param("createdBy") UUID createdBy,
        @Param("personId") UUID personId);

    /** S8 (mezo-d6ivw.12): the active facts several chat turns produced (turn-memory / forget). */
    List<PersonFactEntity> findByCreatedByAndSourceRefKindAndSourceRefIdInAndActiveTrueAndDeletedFalseOrderByCreatedAtAsc(
            UUID createdBy, String sourceRefKind, Collection<String> sourceRefIds);

    /** mezo-r36n9.485.52: what one message or day switched off. */
    List<PersonFactEntity> findByCreatedByAndRetiredByRefAndActiveFalseAndDeletedFalseOrderByRetiredAtAsc(
            UUID createdBy, String retiredByRef);

    /** mezo-r36n9.485.52: the switched-off facts that came from these sources. */
    List<PersonFactEntity> findByCreatedByAndSourceRefKindAndSourceRefIdInAndActiveFalseAndDeletedFalse(
            UUID createdBy, String sourceRefKind, Collection<String> sourceRefIds);

    /** Atlas 2.3 follow-up (mezo-r36n9.485.29): whether any non-deleted fact (active or withdrawn) came from this source. */
    boolean existsByCreatedByAndSourceRefKindAndSourceRefIdAndDeletedFalse(
            UUID createdBy, String sourceRefKind, String sourceRefId);
}
