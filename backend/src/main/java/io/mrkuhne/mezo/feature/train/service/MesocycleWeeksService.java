package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.feature.train.BlockDaysChanged;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.TrainingYearBlockEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.TrainingYearBlockRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.persistence.OwnershipGuard;
import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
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
 * Changes the weeks and the light week of an active, paused or planned run (mezo-r36n9.288.28, spec 2026-12-08 §6.3).
 * The phase curve holds one entry per week ({@code Deload} = the light week): weeks already started keep their entry,
 * new weeks continue the phase of the last ramp week, and the light week is placed where asked (a light week past the
 * new end moves to the last week). The weekly engine reads the curve and ramps the remaining weeks as before; done
 * weeks and their sets are untouched. The end date and the linked year block follow.
 */
@Service
@RequiredArgsConstructor
public class MesocycleWeeksService {

    public static final String WEEKS_INVALID = "TRAIN_MESO_WEEKS_INVALID";
    public static final String WEEKS_OVERLAP = "TRAIN_MESO_WEEKS_OVERLAP";
    static final String DELOAD = "Deload";
    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    private final MesocycleRepository mesocycles;
    private final TrainingYearBlockRepository yearBlocks;
    private final TrainService trainService;
    private final ApplicationEventPublisher events;
    private final ObjectProvider<Clock> clock;

    @Transactional
    public MesocycleResponse update(UUID owner, UUID id, int weeks, Integer lightWeek) {
        MesocycleEntity run = mesocycles.findLockedByIdAndCreatedByAndDeletedFalse(id, owner)
            .orElseThrow(OwnershipGuard::notFound);
        if ("archived".equals(run.getStatus())) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error(ExerciseTechniqueService.RUN_NOT_EDITABLE).build(), HttpStatus.CONFLICT);
        }
        List<String> curve = run.getPhaseCurve() == null ? List.of() : run.getPhaseCurve();
        boolean consolidation = !curve.isEmpty() && curve.stream().allMatch("MEV"::equals);
        int current = startedWeek(run);
        boolean rangeOk = consolidation ? weeks >= 1 && weeks <= 3 : weeks >= 4 && weeks <= 8;
        if (!rangeOk || weeks < current + 1 || (lightWeek != null && (lightWeek < 1 || lightWeek <= current))) {
            throw invalid();
        }
        Integer light = lightWeek == null ? null : Math.min(lightWeek, weeks);
        LocalDate newEnd = run.getStartDate().plusWeeks(weeks);
        mesocycles.findByCreatedByAndStatusAndDeletedFalse(owner, "planned").stream()
            .filter(p -> !p.getId().equals(id) && p.getStartDate() != null)
            .filter(p -> p.getStartDate().isAfter(run.getStartDate()) && p.getStartDate().isBefore(newEnd))
            .min(Comparator.comparing(MesocycleEntity::getStartDate))
            .ifPresent(p -> {
                throw new SystemRuntimeErrorException(
                    SystemMessage.error(WEEKS_OVERLAP).params(List.of(p.getTitle())).build(), HttpStatus.CONFLICT);
            });

        run.setPhaseCurve(curve(curve, weeks, light, current));
        run.setWeeks(weeks);
        run.setEndDate(newEnd);
        if ("active".equals(run.getStatus())) {
            run.setCurrentWeek(MesoWeeks.clampWeek(run.getStartDate(), weeks));
        }
        mesocycles.saveAndFlush(run);
        for (TrainingYearBlockEntity b : yearBlocks.findByCreatedByAndMesocycleIdAndDeletedFalse(owner, id)) {
            b.setWeeks(weeks);
            yearBlocks.save(b);
        }
        events.publishEvent(new BlockDaysChanged(owner));
        return trainService.response(owner, run);
    }

    /**
     * The new curve: started weeks keep their phase; the rest is the old ramp (without its light week), stretched
     * with its last ramp phase or cut, and {@code Deload} at {@code light} (1-based) when given.
     */
    static List<String> curve(List<String> old, int weeks, Integer light, int started) {
        List<String> ramp = new ArrayList<>(old.stream().filter(p -> !DELOAD.equals(p)).toList());
        String tail = ramp.isEmpty() ? "MEV" : ramp.get(ramp.size() - 1);
        List<String> out = new ArrayList<>(weeks);
        int r = 0;
        for (int w = 1; w <= weeks; w++) {
            if (w <= started && w <= old.size()) {
                out.add(old.get(w - 1));
                if (!DELOAD.equals(old.get(w - 1))) r++;
            } else if (light != null && w == light) {
                out.add(DELOAD);
            } else {
                out.add(r < ramp.size() ? ramp.get(r) : tail);
                r++;
            }
        }
        return out;
    }

    /** The meso-week today falls in for a running or paused run (the paused week while paused); 0 for a planned one. */
    private int startedWeek(MesocycleEntity run) {
        if ("paused".equals(run.getStatus()) && run.getPausedWeek() != null) return run.getPausedWeek();
        if (!"active".equals(run.getStatus())) return 0;
        LocalDate today = LocalDate.now(clock.getIfAvailable(Clock::systemUTC).withZone(ZONE));
        return MesoWeeks.weekOf(run.getStartDate(), today, run.getWeeks());
    }

    private static SystemRuntimeErrorException invalid() {
        return new SystemRuntimeErrorException(SystemMessage.error(WEEKS_INVALID).build(), HttpStatus.UNPROCESSABLE_CONTENT);
    }
}
