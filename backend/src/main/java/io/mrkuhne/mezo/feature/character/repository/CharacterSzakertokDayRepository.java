package io.mrkuhne.mezo.feature.character.repository;

import io.mrkuhne.mezo.feature.character.entity.CharacterSzakertokDayEntity;
import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CharacterSzakertokDayRepository extends JpaRepository<CharacterSzakertokDayEntity, UUID> {

    Optional<CharacterSzakertokDayEntity> findByCreatedByAndDay(UUID createdBy, LocalDate day);

    /** A real DELETE (the entity's soft delete would keep the row and trip the unique (owner, day) index on a re-pick). */
    @org.springframework.transaction.annotation.Transactional
    @org.springframework.data.jpa.repository.Modifying(flushAutomatically = true, clearAutomatically = true)
    @org.springframework.data.jpa.repository.Query("delete from CharacterSzakertokDayEntity d where d.id = :id")
    void hardDelete(@org.springframework.data.repository.query.Param("id") UUID id);

    boolean existsByCreatedByAndKindAndRefId(UUID createdBy, String kind, UUID refId);
}
