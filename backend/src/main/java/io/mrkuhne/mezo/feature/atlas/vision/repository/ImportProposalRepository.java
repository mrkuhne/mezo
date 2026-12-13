package io.mrkuhne.mezo.feature.atlas.vision.repository;

import io.mrkuhne.mezo.feature.atlas.vision.entity.ImportProposalEntity;
import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;

public interface ImportProposalRepository extends JpaRepository<ImportProposalEntity, UUID> {

    Optional<ImportProposalEntity> findByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    /** The row lock that makes confirm and undo idempotent under concurrent calls. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<ImportProposalEntity> findWithLockByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    List<ImportProposalEntity> findByCreatedByAndDeletedFalseOrderByCreatedAtDesc(UUID createdBy);

    List<ImportProposalEntity> findByCreatedByAndStatusAndDeletedFalseOrderByCreatedAtDesc(UUID createdBy, String status);

    boolean existsByCreatedByAndSourceSha256AndStatusAndDeletedFalse(UUID createdBy, String sourceSha256, String status);
}
