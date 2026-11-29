package io.mrkuhne.mezo.feature.capacity.service;

import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * The running block's raw plan, never the day-adjustment ledger. Repository only, on purpose: both
 * {@link CapacityTrainAdapter} and {@link LedgerReadAdapter} read it, and the latter sits under train's services.
 */
@Component
@RequiredArgsConstructor
class ActiveBlockPlan {

    private final MesocycleRepository mesocycles;
    private final WorkoutSessionRepository workoutSessions;
    private final ExerciseRepository exercises;

    /**
     * The raw label match of {@code WorkoutService#findPlannedTemplateForDate}, read from the repositories so a
     * ledger-aware train read can never leak back into the ledger's own checks — with the rest-day rule of
     * {@code EffectivePlanService.plannedSession} / {@code ToolText.gymLine}: a template day with no exercises is a
     * rest day, not a session (K3 final review: production keeps empty Saturday/Sunday templates, and counting them
     * made every day a gym day, so no move was ever possible).
     */
    Optional<UUID> plannedTemplate(UUID owner, LocalDate date) {
        return active(owner).flatMap(block -> plannedTemplate(owner, block, date));
    }

    /**
     * The running block is another one than {@code templateSessionId}'s, and has its own session on {@code date}
     * (mezo-kpe9s). Only from the block's start on, and never before {@code notBefore}: a block can start later than
     * its stored start date, and the days before it started are history. A template that is gone, or that belongs to
     * no block, cannot be told apart from the running block's own, so it never counts as another block's.
     */
    boolean anotherBlockTrainsOn(UUID owner, UUID templateSessionId, LocalDate date, LocalDate notBefore) {
        if (date.isBefore(notBefore)) {
            return false;
        }
        return active(owner)
            .filter(block -> !date.isBefore(block.getStartDate()))
            .filter(block -> workoutSessions.findById(templateSessionId)
                .filter(s -> owner.equals(s.getCreatedBy()))
                .map(WorkoutSessionEntity::getMesocycleId)
                .filter(id -> !id.equals(block.getId()))
                .isPresent())
            .flatMap(block -> plannedTemplate(owner, block, date))
            .isPresent();
    }

    private Optional<MesocycleEntity> active(UUID owner) {
        return mesocycles.findByCreatedByAndStatusAndDeletedFalse(owner, "active").stream().findFirst();
    }

    private Optional<UUID> plannedTemplate(UUID owner, MesocycleEntity block, LocalDate date) {
        String label = WorkoutService.HU_DAY_LABELS.get(date.getDayOfWeek().getValue() - 1);
        return workoutSessions.findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(owner, List.of(block.getId()))
            .stream()
            .filter(s -> s.getTemplateSessionId() == null && label.equals(s.getDayLabel()))
            .findFirst()
            .filter(s -> !exercises.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(owner, List.of(s.getId()))
                .isEmpty())
            .map(WorkoutSessionEntity::getId);
    }
}
