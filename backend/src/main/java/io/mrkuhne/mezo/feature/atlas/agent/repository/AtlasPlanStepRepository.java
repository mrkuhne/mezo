package io.mrkuhne.mezo.feature.atlas.agent.repository;

import io.mrkuhne.mezo.feature.atlas.agent.entity.AtlasPlanStepEntity;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AtlasPlanStepRepository extends JpaRepository<AtlasPlanStepEntity, UUID> {

    List<AtlasPlanStepEntity> findByCreatedByAndActionIdAndDeletedFalseOrderByStepIndexAsc(UUID owner, UUID actionId);
}
