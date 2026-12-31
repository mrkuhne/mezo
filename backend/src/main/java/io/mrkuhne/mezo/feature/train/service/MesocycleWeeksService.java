package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.feature.train.BlockDaysChanged;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.TrainingYearBlockEntity;
import io.mrkuhne.mezo.feature.train.entity.MesoWeekProposalEntity;
import io.mrkuhne.mezo.feature.train.repository.MesoWeekProposalRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.TrainingYearBlockRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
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
    private final MesoWeekProposalRepository proposals;
    private final TrainingYearBlockRepository yearBlocks;
    private final WorkoutSessionRepository sessions;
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
        // consolidation = a ramp of only MEV weeks (a light week added to it does not turn it into a full block)
        List<String> ramp = curve.stream().filter(p -> !DELOAD.equals(p)).toList();
        boolean consolidation = !ramp.isEmpty() && ramp.stream().allMatch("MEV"::equals);
        LocalDate today = today();
        int current = startedWeek(run, today);
        if (sessions.existsByCreatedByAndMesocycleIdAndWeekVariantIsNotNull(owner, id)) {
            // full rounds, and the last week is the light one: nothing else to choose (mezo-r36n9.593)
            if (!Rounds.canBe(weeks, curve, current) || (lightWeek != null && lightWeek != weeks)) {
                throw refused(AbTemplate.ROUNDS_INVALID);
            }
            return save(owner, run, weeks, Rounds.curve(curve, weeks, current), today);
        }
        boolean rangeOk = consolidation ? weeks >= 1 && weeks <= 3 : weeks >= 4 && weeks <= 8;
        if (!rangeOk || weeks < current + 1 || (lightWeek != null && (lightWeek < 1 || lightWeek <= current))) {
            throw refused(WEEKS_INVALID);
        }
        // a light week already under way (a started week holds Deload) is spent: never a second one
        boolean lightSpent = curve.stream().limit(current).anyMatch(DELOAD::equals);
        Integer light = lightWeek == null || lightSpent ? null : Math.min(lightWeek, weeks);
        return save(owner, run, weeks, curve(curve, weeks, light, current), today);
    }

    /** Writes the new length and curve, and everything that follows them: the end, open proposals, the year block. */
    private MesocycleResponse save(UUID owner, MesocycleEntity run, int weeks, List<String> curve, LocalDate today) {
        UUID id = run.getId();
        LocalDate newEnd = run.getStartDate().plusWeeks(weeks);
        mesocycles.findByCreatedByAndStatusAndDeletedFalse(owner, "planned").stream()
            .filter(p -> !p.getId().equals(id) && p.getStartDate() != null)
            .filter(p -> p.getStartDate().isAfter(run.getStartDate()) && p.getStartDate().isBefore(newEnd))
            .min(Comparator.comparing(MesocycleEntity::getStartDate))
            .ifPresent(p -> {
                throw new SystemRuntimeErrorException(
                    SystemMessage.error(WEEKS_OVERLAP).params(List.of(p.getTitle())).build(), HttpStatus.CONFLICT);
            });

        run.setPhaseCurve(curve);
        run.setWeeks(weeks);
        run.setEndDate(newEnd);
        if ("active".equals(run.getStatus())) {
            run.setCurrentWeek(MesoWeeks.weekOf(run.getStartDate(), today, weeks));
        }
        mesocycles.saveAndFlush(run);
        // a pending week proposal for a week that no longer exists expires (as on delete)
        for (MesoWeekProposalEntity p : proposals.findByCreatedByAndMesocycleIdAndStatus(owner, id,
                MesoWeekProposalEntity.STATUS_PENDING)) {
            if (p.getWeek() != null && p.getWeek() > weeks) {
                p.setStatus(MesoWeekProposalEntity.STATUS_EXPIRED);
                proposals.save(p);
            }
        }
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
    private static int startedWeek(MesocycleEntity run, LocalDate today) {
        if ("paused".equals(run.getStatus()) && run.getPausedWeek() != null) return run.getPausedWeek();
        if (!"active".equals(run.getStatus())) return 0;
        return MesoWeeks.weekOf(run.getStartDate(), today, run.getWeeks());
    }

    private LocalDate today() {
        return LocalDate.now(clock.getIfAvailable(Clock::systemUTC).withZone(ZONE));
    }

    private static SystemRuntimeErrorException refused(String code) {
        return new SystemRuntimeErrorException(SystemMessage.error(code).build(), HttpStatus.UNPROCESSABLE_CONTENT);
    }
}
