package io.mrkuhne.mezo.feature.habit.repository;

import io.mrkuhne.mezo.feature.habit.entity.HabitChainPauseEntity;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HabitChainPauseRepository extends JpaRepository<HabitChainPauseEntity, UUID> {

    List<HabitChainPauseEntity> findByChainIdOrderByPausedOnAsc(UUID chainId);

    List<HabitChainPauseEntity> findByCreatedBy(UUID createdBy);
}
