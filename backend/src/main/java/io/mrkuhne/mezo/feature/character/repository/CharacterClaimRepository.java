package io.mrkuhne.mezo.feature.character.repository;

import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CharacterClaimRepository extends JpaRepository<CharacterClaimEntity, UUID> {

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @org.springframework.data.jpa.repository.Query("select c from CharacterClaimEntity c where c.id = :id and c.createdBy = :owner")
    Optional<CharacterClaimEntity> lockOwned(UUID id, UUID owner);

    List<CharacterClaimEntity> findByCreatedByAndDimensionIdAndStatusOrderByConfidenceDesc(
            UUID createdBy, UUID dimensionId, String status);

    /** Every ACTIVE claim for an owner, across all dimensions (Karakter spec §6, mezo-1gim.5) —
     *  the konzílium round's "meglévő aktív állítások" context, filtered per expert by dimension. */
    List<CharacterClaimEntity> findByCreatedByAndStatusOrderByConfidenceDesc(UUID createdBy, String status);

    /** Owner-scoped claim lookup regardless of status — feedback (mezo-1gim.10) needs to tell
     *  "no such claim" (404) apart from "already retired" (409), unlike the ACTIVE-only finder
     *  above. */
    Optional<CharacterClaimEntity> findByIdAndCreatedBy(UUID id, UUID createdBy);

    /** ACTIVE claims neither moved nor re-examined since {@code cutoff}, the longest-untouched first
     *  (mezo-r36n9.344): the nightly council feeds a few of them back to their expert for review. */
    @org.springframework.data.jpa.repository.Query(value = """
            select * from character_claim
            where created_by = :owner and is_deleted = false and status = 'ACTIVE'
              and coalesce(reviewed_at, updated_at) < :cutoff
            order by coalesce(reviewed_at, updated_at) asc, id asc
            limit :limit
            """, nativeQuery = true)
    List<CharacterClaimEntity> findStaleForReview(UUID owner, java.time.Instant cutoff, int limit);

    /** Stamps the review without touching {@code updated_at} — a review that keeps a claim is not a
     *  change of the claim, and the council's publish guard compares {@code updated_at}. */
    // flushAutomatically: pending entity changes (which now map reviewed_at) are written BEFORE the stamp,
    // so a dirty claim in the same transaction can never overwrite it afterwards.
    @org.springframework.data.jpa.repository.Modifying(flushAutomatically = true, clearAutomatically = true)
    @org.springframework.data.jpa.repository.Query(value =
            "update character_claim set reviewed_at = :at where created_by = :owner and id in (:ids)",
            nativeQuery = true)
    int markReviewed(UUID owner, java.util.Collection<UUID> ids, java.time.Instant at);

    /** The opinions the Szakértők row may ask about (mezo-r36n9.362): ACTIVE, not sensitive, by a shown expert, never
     *  answered or not within the re-ask gap ({@code answeredBefore}); the longest-untouched first. */
    @org.springframework.data.jpa.repository.Query(value = """
            select * from character_claim
            where created_by = :owner and is_deleted = false and status = 'ACTIVE' and not sensitive
              and proposed_by in (:experts)
              and (answered_at is null or answered_at < :answeredBefore)
            order by coalesce(reviewed_at, updated_at) asc, id asc
            limit :limit
            """, nativeQuery = true)
    List<CharacterClaimEntity> findAskable(UUID owner, java.time.Instant answeredBefore,
                                           java.util.Collection<String> experts, int limit);
}
