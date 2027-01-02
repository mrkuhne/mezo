package io.mrkuhne.mezo.feature.capacity.service;

import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.BlockDaysReader;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * The blocks' raw plans, never the day-adjustment ledger. Repository only, on purpose: both
 * {@link CapacityTrainAdapter} and {@link LedgerReadAdapter} read it, and the latter sits under train's services.
 */
@Component
@RequiredArgsConstructor
class BlockPlan {

    private final MesocycleRepository mesocycles;
    private final WorkoutSessionRepository workoutSessions;
    private final ExerciseRepository exercises;
    private final BlockDaysReader blockDays;

    /**
     * The raw label match of {@code WorkoutService#findPlannedTemplateForDate}, read from the repositories so a
     * ledger-aware train read can never leak back into the ledger's own checks — with the rest-day rule of
     * {@code EffectivePlanService.plannedSession} / {@code ToolText.gymLine}: a template day with no exercises is a
     * rest day, not a session (K3 final review: production keeps empty Saturday/Sunday templates, and counting them
     * made every day a gym day, so no move was ever possible).
     */
    Optional<UUID> plannedTemplate(UUID owner, LocalDate date) {
        return active(owner).flatMap(block -> plannedTemplate(owner, block.getId(), date));
    }

    /** {@code blockId} (running or not) has its own session on {@code date}: its weekday's day in the date's own week
     *  when it alternates two (mezo-r36n9.593); a rest day has none. */
    boolean trainsOn(UUID owner, UUID blockId, LocalDate date) {
        return plannedTemplate(owner, blockId, date).isPresent();
    }

    /**
     * The running block, when it is another one than {@code templateSessionId}'s. The template may be gone: its block
     * was thrown away, or a re-arranged week replaced it — its row still names its block. A template without a block
     * belongs to no plan, so nothing takes over from it.
     */
    Optional<UUID> runningBlockOtherThanOf(UUID owner, UUID templateSessionId) {
        return workoutSessions.findMesocycleIdIncludingDeleted(templateSessionId, owner)
            .flatMap(own -> active(owner).map(MesocycleEntity::getId).filter(id -> !id.equals(own)));
    }

    /** The template was trained on {@code date}. */
    boolean trainedOn(UUID owner, UUID templateSessionId, LocalDate date) {
        return workoutSessions.findDoneInstancesBetween(owner, date, date).stream()
            .anyMatch(s -> templateSessionId.equals(s.getTemplateSessionId()));
    }

    private Optional<MesocycleEntity> active(UUID owner) {
        return mesocycles.findByCreatedByAndStatusAndDeletedFalse(owner, "active").stream().findFirst();
    }

    private Optional<UUID> plannedTemplate(UUID owner, UUID blockId, LocalDate date) {
        return blockDays.of(owner, blockId).at(date)
            .filter(s -> !exercises.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(owner, List.of(s.getId()))
                .isEmpty())
            .map(WorkoutSessionEntity::getId);
    }
}
