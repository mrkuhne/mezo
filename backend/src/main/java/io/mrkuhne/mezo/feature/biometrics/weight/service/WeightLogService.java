package io.mrkuhne.mezo.feature.biometrics.weight.service;

import io.mrkuhne.mezo.api.dto.LogWeightRequest;
import io.mrkuhne.mezo.api.dto.WeightLogResponse;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.mapper.WeightLogMapper;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.goal.engine.service.GoalEngineService;
import java.util.List;
import java.util.UUID;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class WeightLogService {

    private final WeightLogRepository repository;
    private final WeightLogMapper mapper;
    private final GoalEngineService goalEngineService;
    private final ApplicationEventPublisher eventPublisher;

    public List<WeightLogResponse> list(UUID createdBy) {
        return repository.findAllOwned(createdBy).stream().map(mapper::toResponse).toList();
    }

    @Transactional
    public WeightLogResponse log(UUID createdBy, LogWeightRequest req) {
        WeightLogEntity e = new WeightLogEntity();
        e.setCreatedBy(createdBy); // server-side from principal, never from client
        e.setDate(req.getDate());
        e.setWeightKg(req.getWeightKg());
        e.setNote(req.getNote());
        WeightLogResponse resp = mapper.toResponse(repository.save(e));
        // The spine moved (G5 trigger): recompute the owner's ACTIVE goal so its prescription
        // reflects the new weight trend. The G1 lifecycle enforces at most one active goal; if there
        // is none, skip gracefully — a weigh-in must never depend on having a goal.
        goalEngineService.recomputeActiveGoal(createdBy);
        // AFTER_COMMIT listener (CompanionMessageEventListener) reacts once this row is durable.
        eventPublisher.publishEvent(new WeightLogSavedEvent(createdBy, req.getDate()));
        return resp;
    }

    /** The owner's live weigh-in is still there (the chat card's undo asks before it deletes, mezo-r36n9.407). */
    public boolean exists(UUID createdBy, UUID id) {
        return repository.findByIdAndCreatedByAndDeletedFalse(id, createdBy).isPresent();
    }

    /**
     * Takes a weigh-in back (soft delete). The caller recomputes the active goal: a second call to the goal slice from
     * here would widen the frozen biometrics↔goal cycle (mezo-ah18.15).
     */
    @Transactional
    public void delete(UUID createdBy, UUID id) {
        WeightLogEntity e = repository.findByIdAndCreatedByAndDeletedFalse(id, createdBy)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        repository.delete(e); // @SQLDelete → soft delete
        repository.flush();
        eventPublisher.publishEvent(new WeightLogSavedEvent(createdBy, e.getDate()));
    }

    @Transactional(readOnly = true)
    public java.util.Optional<WeightLogEntity> find(UUID createdBy, UUID id) {
        return repository.findByIdAndCreatedByAndDeletedFalse(id, createdBy);
    }

    /**
     * Corrects a weigh-in where it stands: a new row would become the day's latest and win over one logged after it.
     * The caller recomputes the goal, as after a delete.
     */
    @Transactional
    public void correct(UUID createdBy, UUID id, java.math.BigDecimal weightKg, java.time.LocalDate date) {
        WeightLogEntity e = find(createdBy, id).orElseThrow(() -> new SystemRuntimeErrorException(
            SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        var was = e.getDate();
        e.setWeightKg(weightKg);
        e.setDate(date);
        repository.saveAndFlush(e);
        eventPublisher.publishEvent(new WeightLogSavedEvent(createdBy, date));
        if (!was.equals(date)) {
            eventPublisher.publishEvent(new WeightLogSavedEvent(createdBy, was));
        }
    }

    /** Takes {@link #delete} back. The caller recomputes the goal, as after a delete. */
    @Transactional
    public void restore(UUID createdBy, UUID id) {
        if (repository.restore(id, createdBy) == 1) {
            repository.findByIdAndCreatedByAndDeletedFalse(id, createdBy)
                .ifPresent(e -> eventPublisher.publishEvent(new WeightLogSavedEvent(createdBy, e.getDate())));
        }
    }
}
