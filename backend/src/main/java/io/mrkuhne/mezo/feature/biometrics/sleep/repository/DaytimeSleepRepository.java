package io.mrkuhne.mezo.feature.biometrics.sleep.repository;

import io.mrkuhne.mezo.feature.biometrics.sleep.entity.DaytimeSleepEntity;
import io.mrkuhne.mezo.techcore.persistence.OwnedRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public interface DaytimeSleepRepository extends OwnedRepository<DaytimeSleepEntity> {

    List<DaytimeSleepEntity> findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscStartTimeAsc(
        UUID createdBy, LocalDate from, LocalDate to);
}
