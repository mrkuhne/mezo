package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.config.TrainProperties;
import io.mrkuhne.mezo.feature.train.entity.GymScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.entity.SportScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.repository.GymScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.repository.RunningBlockRepository;
import io.mrkuhne.mezo.feature.train.repository.SportScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.service.sport.SportWorkoutKinds;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Weekly SCHEDULED training energy (kcal/day) from the owner's recurring gym + sport slots, via the
 * net activity-energy model ({@link ActivityEnergyModel}), moderate band; the weekly plan is a base
 * the served target spreads evenly (spec D2). Running is goal-linked + segment-dependent, so it is
 * exposed as a per-session primitive for the projection to weight per segment. Rest energy
 * (kcal/hour) is a parameter (biometrics/the activity model owns its derivation).
 */
@Service
@RequiredArgsConstructor
public class WeeklyScheduledActivityService {

    private static final String KIND_GYM = "gym";
    private static final String KIND_RUN = "run";
    private static final int DAYS_PER_WEEK = 7;
    private static final int SCALE = 2;

    private final GymScheduleSlotRepository gymRepo;
    private final SportScheduleSlotRepository sportRepo;
    private final RunningBlockRepository runningBlockRepository;
    private final TrainProperties props;
    private final ActivityEnergyModel activityEnergyModel;

    /** Total current scheduled EAT (kcal/day): gym+sport + the owner's currently-active running block. The bootstrap snapshot. */
    @Transactional(readOnly = true)
    public BigDecimal totalWeeklyEatKcalPerDay(UUID userId, BigDecimal restKcalPerHour) {
        return scheduledWeeklyEatKcalPerDay(userId, restKcalPerHour)
            .add(runWeeklyEatKcalPerDay(currentActiveRunningSessions(userId), restKcalPerHour));
    }

    /** Sessions/week of the owner's currently active running block (0 when none / no structure). */
    private int currentActiveRunningSessions(UUID userId) {
        return runningBlockRepository.findByCreatedByAndStatusAndDeletedFalse(userId, "active").stream()
            .findFirst()
            .map(b -> b.getStructure() == null || b.getStructure().weeks() == null || b.getStructure().weeks().isEmpty()
                ? 0
                : (b.getStructure().weeks().get(0).sessions() == null ? 0 : b.getStructure().weeks().get(0).sessions().size()))
            .orElse(0);
    }

    /** Gym + sport recurring weekly schedule energy ÷ 7 (kcal/day). Segment-independent. */
    @Transactional(readOnly = true)
    public BigDecimal scheduledWeeklyEatKcalPerDay(UUID userId, BigDecimal restKcalPerHour) {
        BigDecimal weekly = BigDecimal.ZERO;
        for (GymScheduleSlotEntity g : gymRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(userId)) {
            weekly = weekly.add(blockKcal(KIND_GYM, props.gymDefaultMinutes(), restKcalPerHour));
        }
        for (SportScheduleSlotEntity s : sportRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(userId)) {
            weekly = weekly.add(blockKcal(s.getSport(), s.getDurationMin(), restKcalPerHour));
        }
        return weekly.divide(BigDecimal.valueOf(DAYS_PER_WEEK), SCALE, RoundingMode.HALF_UP);
    }

    /**
     * One planned weekly block of a DRAFT schedule (Boop B6 Évad, mezo-r36n9.16): {@code kind} is {@code "gym"} or a
     * sport code; {@code durationMin = 0} on a gym slot means the configured default (gym slots carry no duration).
     */
    public record DraftSlot(String kind, int durationMin) {
    }

    /**
     * The weekly EAT (kcal/day) a DRAFT gym + sport slot list would schedule — the same model and rounding as
     * {@link #scheduledWeeklyEatKcalPerDay}, over the given slots instead of the repositories. Pure: reads and
     * writes nothing, so a season preview can price a schedule before it is accepted.
     */
    public BigDecimal draftWeeklyEatKcalPerDay(List<DraftSlot> slots, BigDecimal restKcalPerHour) {
        BigDecimal weekly = BigDecimal.ZERO;
        for (DraftSlot slot : slots) {
            weekly = weekly.add(blockKcal(slot.kind(), draftMinutes(slot), restKcalPerHour));
        }
        return weekly.divide(BigDecimal.valueOf(DAYS_PER_WEEK), SCALE, RoundingMode.HALF_UP);
    }

    /** Net kcal of one draft slot at the moderate band (gym 0 min → the configured default). */
    public BigDecimal draftSlotKcal(DraftSlot slot, BigDecimal restKcalPerHour) {
        return blockKcal(slot.kind(), draftMinutes(slot), restKcalPerHour);
    }

    private int draftMinutes(DraftSlot slot) {
        return KIND_GYM.equals(slot.kind()) && slot.durationMin() <= 0 ? props.gymDefaultMinutes() : slot.durationMin();
    }

    /** Distinct scheduled training weekdays (0=Mon..6=Sun): gym ∪ sport recurring slots. Running is
     *  goal-linked/per-segment, so the projection unions its days itself (slice 3 day-type split). */
    @Transactional(readOnly = true)
    public Set<Integer> scheduledTrainingDayOfWeeks(UUID userId) {
        Set<Integer> days = new TreeSet<>();
        gymRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(userId)
            .forEach(g -> days.add(g.getDayOfWeek()));
        sportRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(userId)
            .stream().filter(s -> !SportWorkoutKinds.isWalk(s.getSport())) // a walk is no training day
            .forEach(s -> days.add(s.getDayOfWeek()));
        return days;
    }

    /** One running kind × sessionsPerWeek ÷ 7 (kcal/day). The projection weights this per segment. */
    public BigDecimal runWeeklyEatKcalPerDay(int sessionsPerWeek, BigDecimal restKcalPerHour) {
        if (sessionsPerWeek <= 0) {
            return BigDecimal.ZERO;
        }
        return blockKcal(KIND_RUN, props.runDefaultMinutes(), restKcalPerHour)
            .multiply(BigDecimal.valueOf(sessionsPerWeek))
            .divide(BigDecimal.valueOf(DAYS_PER_WEEK), SCALE, RoundingMode.HALF_UP);
    }

    /**
     * Net kcal of one planned block at the moderate band (a plan carries no felt effort). 0 when rest energy is unknown,
     * and for a walk: it raises no food budget (mezo-r36n9.547).
     */
    public BigDecimal blockKcal(String kind, int durationMin, BigDecimal restKcalPerHour) {
        if (SportWorkoutKinds.isWalk(kind)) {
            return BigDecimal.ZERO;
        }
        return BigDecimal.valueOf(activityEnergyModel.netKcal(kind, null, durationMin, restKcalPerHour).orElse(0));
    }
}
