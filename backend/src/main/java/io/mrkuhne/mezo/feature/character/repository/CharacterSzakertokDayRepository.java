package io.mrkuhne.mezo.feature.character.repository;

import io.mrkuhne.mezo.feature.character.entity.CharacterSzakertokDayEntity;
import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CharacterSzakertokDayRepository extends JpaRepository<CharacterSzakertokDayEntity, UUID> {

    Optional<CharacterSzakertokDayEntity> findByCreatedByAndDay(UUID createdBy, LocalDate day);

    boolean existsByCreatedByAndKindAndRefId(UUID createdBy, String kind, UUID refId);
}
