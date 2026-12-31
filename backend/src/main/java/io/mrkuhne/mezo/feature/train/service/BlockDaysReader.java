package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Reads a block's {@link BlockDays} (mezo-r36n9.593). Repositories only, so every reader of "is this a gym day" can use
 * it without a cycle — {@link PlannedSkipService} and the capacity ledger's own checks included.
 */
@Component
@RequiredArgsConstructor
public class BlockDaysReader {

    private final MesocycleRepository mesocycles;
    private final WorkoutSessionRepository sessions;
    private final ExerciseRepository exercises;

    /** The running block's days; {@link BlockDays#NONE} when none runs. */
    public BlockDays active(UUID owner) {
        return mesocycles.findByCreatedByAndStatusAndDeletedFalse(owner, "active").stream().findFirst()
            .map(run -> of(owner, run)).orElse(BlockDays.NONE);
    }

    /** One block's days, running or not. */
    public BlockDays of(UUID owner, UUID blockId) {
        return mesocycles.findByIdAndCreatedByAndDeletedFalse(blockId, owner).map(run -> of(owner, run))
            .orElse(BlockDays.NONE);
    }

    BlockDays of(UUID owner, MesocycleEntity run) {
        List<WorkoutSessionEntity> rows = sessions.findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(owner, List.of(run.getId()));
        Set<UUID> training = !WeekVariant.alternates(rows) ? Set.of()
            : exercises.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(owner,
                    rows.stream().filter(r -> r.getTemplateSessionId() == null).map(WorkoutSessionEntity::getId).toList())
                .stream().map(ExerciseEntity::getWorkoutSessionId).collect(Collectors.toSet());
        return new BlockDays(run.getStartDate(), run.getWeeks(), rows, training);
    }
}
