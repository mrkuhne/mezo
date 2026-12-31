package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MemoryForgetVetoRepository extends JpaRepository<MemoryForgetVetoEntity, UUID> {

    boolean existsByCreatedByAndDomainAndVetoKeyAndDeletedFalse(UUID createdBy, String domain, String vetoKey);

    List<MemoryForgetVetoEntity> findByCreatedByAndDomainAndVetoKeyInAndDeletedFalse(UUID createdBy, String domain,
                                                                                     java.util.Collection<String> vetoKeys);

    List<MemoryForgetVetoEntity> findByCreatedByAndDomainAndDeletedFalse(UUID createdBy, String domain);

    /**
     * Atlas 1.4 (tool-parity): the owner's newest forget moment — a veto (fact / drawer / Tudás forget, a rejected
     * proposal) or a chat forget request row — or null. Stored tool evidence older than this may quote what was
     * forgotten, so the history replay leaves it out.
     */
    @org.springframework.data.jpa.repository.Query(value = """
            select greatest(
              (select max(v.created_at) from memory_forget_veto v where v.created_by = :user and v.is_deleted = false),
              (select max(m.created_at) from ai_message m where m.created_by = :user and m.is_deleted = false
                 and m.forgotten_memories is not null))
            """, nativeQuery = true)
    java.time.Instant newestForgetAt(@org.springframework.data.repository.query.Param("user") UUID user);
}
