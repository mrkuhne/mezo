package io.mrkuhne.mezo.feature.credit.repository;

import io.mrkuhne.mezo.feature.credit.entity.CreditAccountEntity;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface CreditAccountRepository extends JpaRepository<CreditAccountEntity, UUID> {

    /** The per-account row lock every balance change takes (spec §4.6 Ledger invariants). */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from CreditAccountEntity a where a.userId = :userId")
    Optional<CreditAccountEntity> lockFor(@Param("userId") UUID userId);

    /** Creates the account row once; a concurrent creator is a no-op. */
    @Modifying
    @Query(value = "insert into credit_account (user_id, tier, tier_comped, cycle_anchor, created_at, updated_at) "
            + "values (:userId, :tier, false, current_date, :now, :now) on conflict (user_id) do nothing",
            nativeQuery = true)
    void createIfMissing(@Param("userId") UUID userId, @Param("tier") String tier, @Param("now") Instant now);

    /** The account a subscription belongs to (a server notification without an app account token). */
    Optional<CreditAccountEntity> findFirstByAppleOriginalTransactionId(String appleOriginalTransactionId);
}
