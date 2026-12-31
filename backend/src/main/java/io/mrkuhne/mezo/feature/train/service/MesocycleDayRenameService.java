package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.persistence.OwnershipGuard;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Renames one day of an active, paused or planned run (mezo-r36n9.288.28, spec 2026-12-08 §6.6). Only the template
 * day's label changes; a workout already logged copied the name when it started and keeps it. In a block that alternates
 * two weeks the name is the workout's: every day of it is renamed ({@link LinkedRows}).
 */
@Service
@RequiredArgsConstructor
public class MesocycleDayRenameService {

    public static final String DAY_NAME_INVALID = "TRAIN_DAY_NAME_INVALID";
    static final int MAX = 40;

    private final MesocycleRepository mesocycles;
    private final WorkoutSessionRepository sessions;
    private final TrainService trainService;
    private final LinkedRows linkedRows;

    @Transactional
    public MesocycleResponse rename(UUID owner, UUID mesoId, UUID dayId, String name) {
        MesocycleEntity run = mesocycles.findByIdAndCreatedByAndDeletedFalse(mesoId, owner)
            .orElseThrow(OwnershipGuard::notFound);
        WorkoutSessionEntity day = OwnershipGuard.ownedOrThrow(sessions.findById(dayId)
            .filter(s -> mesoId.equals(s.getMesocycleId()) && s.getTemplateSessionId() == null), owner);
        if ("archived".equals(run.getStatus())) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error(ExerciseTechniqueService.RUN_NOT_EDITABLE).build(), HttpStatus.CONFLICT);
        }
        String trimmed = name == null ? "" : name.strip();
        if (trimmed.isEmpty() || trimmed.length() > MAX) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error(DAY_NAME_INVALID).build(), HttpStatus.UNPROCESSABLE_CONTENT);
        }
        List<WorkoutSessionEntity> days = linkedRows.days(owner, day);
        days.forEach(d -> d.setType(trimmed));
        sessions.saveAllAndFlush(days);
        return trainService.response(owner, run);
    }
}
