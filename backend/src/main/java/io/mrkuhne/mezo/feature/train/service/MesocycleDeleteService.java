package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.BlockDaysChanged;
import io.mrkuhne.mezo.feature.train.entity.MesoWeekProposalEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.TrainingYearBlockEntity;
import io.mrkuhne.mezo.feature.train.repository.MesoWeekProposalRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleReportRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.MuscleGroupVolumeLogRepository;
import io.mrkuhne.mezo.feature.train.repository.TrainingYearBlockRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.persistence.OwnershipGuard;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Deletes a run in any state (mezo-r36n9.288.28, spec 2026-12-08 §6.2) — one transaction: the run, its report and its
 * volume rows are soft-deleted, its pending week proposals expire, and the year block it fills goes back to planned.
 * Everything he logged stays exactly as it is: workout instances, their sets, records and the last weights. The run's
 * template days and their exercise rows are kept too (logged sets point at those exercise rows); with the run gone
 * nothing reads them as a plan any more. The template the run came from is never deleted here.
 */
@Service
@RequiredArgsConstructor
public class MesocycleDeleteService {

    private final MesocycleRepository mesocycles;
    private final WorkoutSessionRepository sessions;
    private final MesocycleReportRepository reports;
    private final MuscleGroupVolumeLogRepository volumeLogs;
    private final MesoWeekProposalRepository proposals;
    private final TrainingYearBlockRepository yearBlocks;
    private final ApplicationEventPublisher events;

    @Transactional
    public void delete(UUID owner, UUID id) {
        MesocycleEntity run = mesocycles.findLockedByIdAndCreatedByAndDeletedFalse(id, owner)
            .orElseThrow(OwnershipGuard::notFound);
        if (sessions.existsByCreatedByAndMesocycleIdAndStatusAndTemplateSessionIdIsNotNull(owner, id, "active")) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error(TrainService.TRAIN_DAY_WORKOUT_RUNNING).build(), HttpStatus.CONFLICT);
        }
        reports.findByMesocycleIdAndCreatedByAndDeletedFalse(id, owner).ifPresent(reports::delete);
        volumeLogs.deleteAll(volumeLogs.findByCreatedByAndMesocycleIdInOrderByMuscleAsc(owner, List.of(id)));
        for (MesoWeekProposalEntity p : proposals.findByCreatedByAndMesocycleIdAndStatus(owner, id,
                MesoWeekProposalEntity.STATUS_PENDING)) {
            p.setStatus(MesoWeekProposalEntity.STATUS_EXPIRED);
        }
        for (TrainingYearBlockEntity b : yearBlocks.findByCreatedByAndMesocycleIdAndDeletedFalse(owner, id)) {
            b.setMesocycleId(null);
            b.setStatus(YearGenerator.PLANNED);
            yearBlocks.save(b);
        }
        mesocycles.delete(run);
        events.publishEvent(new BlockDaysChanged(owner));
    }
}
