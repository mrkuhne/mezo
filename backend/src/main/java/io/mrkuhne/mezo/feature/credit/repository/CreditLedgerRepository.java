package io.mrkuhne.mezo.feature.credit.repository;

import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.CreditLedgerEntity;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface CreditLedgerRepository extends JpaRepository<CreditLedgerEntity, UUID> {

    boolean existsByCreatedByAndSourceKey(UUID createdBy, String sourceKey);

    /** Rows of one kind since an instant whose source key starts with a prefix (today's earnings of one kind). */
    @Query("select l from CreditLedgerEntity l where l.createdBy = :userId and l.kind = :kind "
            + "and l.createdAt >= :since and l.sourceKey like concat(:prefix, '%')")
    List<CreditLedgerEntity> since(@Param("userId") UUID userId, @Param("kind") CreditKind kind,
            @Param("since") Instant since, @Param("prefix") String prefix);
}
