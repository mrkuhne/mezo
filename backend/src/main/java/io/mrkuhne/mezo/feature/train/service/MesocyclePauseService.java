package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.feature.train.MesocyclePaused;
import io.mrkuhne.mezo.feature.train.MesocycleResumed;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.persistence.OwnershipGuard;
import java.time.Clock;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Pause and resume a running block (mezo-r36n9.288.28, spec 2026-12-08 §6.1). A paused run is not training: every
 * "training today" reader keeps asking for {@code status = 'active'} and so skips it, while the readers of "the current
 * run" ({@link MesocycleRepository#findCurrent}) still find it. Resume moves the dates by whole weeks — the shift
 * kímélő mód uses ({@link RecoveryReturnPolicy#shiftDays}) — so today falls in the week it stopped in; the same day
 * as the pause the shift is 0, which is the undo. A planned run the new end would reach moves later.
 */
@Service
@RequiredArgsConstructor
public class MesocyclePauseService {

    public static final String NOT_PAUSED = "TRAIN_MESO_NOT_PAUSED";
    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    private final MesocycleRepository mesocycles;
    private final WorkoutSessionRepository sessions;
    private final TrainService trainService;
    private final ApplicationEventPublisher events;
    private final ObjectProvider<Clock> clock;

    @Transactional
    public MesocycleResponse pause(UUID owner, UUID id) {
        MesocycleEntity run = locked(owner, id);
        if ("paused".equals(run.getStatus())) {
            return trainService.response(owner, run);
        }
        if (!"active".equals(run.getStatus())) {
            throw conflict(MesoTemplateService.MESO_NOT_ACTIVE);
        }
        if (sessions.existsByCreatedByAndMesocycleIdAndStatusAndTemplateSessionIdIsNotNull(owner, id, "active")) {
            throw conflict(TrainService.TRAIN_DAY_WORKOUT_RUNNING);
        }
        LocalDate today = today();
        run.setStatus("paused");
        run.setPausedOn(today);
        run.setPausedWeek(MesoWeeks.weekOf(run.getStartDate(), today, run.getWeeks()));
        mesocycles.saveAndFlush(run);
        events.publishEvent(new MesocyclePaused(owner, id));
        return trainService.response(owner, run);
    }

    @Transactional
    public MesocycleResponse resume(UUID owner, UUID id) {
        MesocycleEntity run = locked(owner, id);
        if (!"paused".equals(run.getStatus())) {
            throw conflict(NOT_PAUSED);
        }
        LocalDate today = today();
        int week = run.getPausedWeek() == null ? 1 : run.getPausedWeek();
        int shift = RecoveryReturnPolicy.shiftDays(run.getStartDate(), today, week);
        LocalDate oldStart = run.getStartDate();
        run.setStartDate(run.getStartDate().plusDays(shift));
        if (run.getEndDate() != null) {
            run.setEndDate(run.getEndDate().plusDays(shift));
        }
        run.setStatus("active");
        run.setCurrentWeek(MesoWeeks.weekOf(run.getStartDate(), today, run.getWeeks()));
        run.setPausedOn(null);
        run.setPausedWeek(null);
        mesocycles.saveAndFlush(run);
        if (shift > 0) {
            pushPlannedRuns(owner, run, oldStart);
        }
        events.publishEvent(new MesocycleResumed(owner, id));
        return trainService.response(owner, run);
    }

    /**
     * A planned run after the paused run (by its start BEFORE the shift — a long pause leaves it in the past) that
     * starts before the resumed run's new end moves to start at that end, keeping its length; one that alternates two
     * weeks moves to the Monday on or after it, its only starting day (mezo-r36n9.593).
     */
    private void pushPlannedRuns(UUID owner, MesocycleEntity run, LocalDate oldStart) {
        LocalDate next = run.getEndDate();
        if (next == null) return;
        for (MesocycleEntity p : mesocycles.findByCreatedByAndStatusAndDeletedFalse(owner, "planned").stream()
                .filter(p -> p.getStartDate() != null && p.getStartDate().isAfter(oldStart))
                .sorted(Comparator.comparing(MesocycleEntity::getStartDate)).toList()) {
            if (!p.getStartDate().isBefore(next)) break;
            LocalDate start = alternates(owner, p) ? next.with(TemporalAdjusters.nextOrSame(DayOfWeek.MONDAY)) : next;
            long shift = ChronoUnit.DAYS.between(p.getStartDate(), start);
            p.setStartDate(p.getStartDate().plusDays(shift));
            if (p.getEndDate() != null) p.setEndDate(p.getEndDate().plusDays(shift));
            mesocycles.save(p);
            next = p.getEndDate() == null ? next : p.getEndDate();
        }
    }

    private boolean alternates(UUID owner, MesocycleEntity run) {
        return WeekVariant.alternates(sessions.findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(owner, List.of(run.getId())));
    }

    private MesocycleEntity locked(UUID owner, UUID id) {
        return mesocycles.findLockedByIdAndCreatedByAndDeletedFalse(id, owner).orElseThrow(OwnershipGuard::notFound);
    }

    private LocalDate today() {
        return LocalDate.now(clock.getIfAvailable(Clock::systemUTC).withZone(ZONE));
    }

    private static SystemRuntimeErrorException conflict(String code) {
        return new SystemRuntimeErrorException(SystemMessage.error(code).build(), HttpStatus.CONFLICT);
    }
}
