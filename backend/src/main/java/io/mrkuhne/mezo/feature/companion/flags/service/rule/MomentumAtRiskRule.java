package io.mrkuhne.mezo.feature.companion.flags.service.rule;

import io.mrkuhne.mezo.feature.companion.flags.config.FlagProperties;
import io.mrkuhne.mezo.feature.companion.flags.entity.FlagPayloadEnvelope;
import io.mrkuhne.mezo.feature.companion.flags.service.FlagKey;
import io.mrkuhne.mezo.feature.companion.flags.service.FlagRule;
import io.mrkuhne.mezo.feature.companion.flags.service.FlagVerdict;
import io.mrkuhne.mezo.feature.companion.flags.service.UnavailableReason;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.MetricSeriesService;
import io.mrkuhne.mezo.feature.train.entity.GymScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Kind;
import io.mrkuhne.mezo.feature.train.port.TrainDayAdjustmentPort;
import io.mrkuhne.mezo.feature.train.repository.GymScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.BlockDaysReader;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MomentumAtRiskRule implements FlagRule {

    private final MetricSeriesService metricSeriesService;
    private final FlagProperties properties;
    private final GymScheduleSlotRepository gymScheduleSlotRepository;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final PlannedSkipService plannedSkipService;
    /** Boop B7 K3 (mezo-r36n9.17): an accepted move re-dates a planned gym day. */
    private final TrainDayAdjustmentPort dayAdjustments;
    private final BlockDaysReader blockDays;

    /**
     * Habit completions in the recent window vs the baseline window before it, AND at least one
     * PLANNED gym day (a {@code gym_schedule_slot} on that weekday) with no completed workout.
     * Both windows end YESTERDAY: today is still in progress, and counting its unfinished habits
     * as a collapse would flag every morning.
     */
    @Override
    public FlagVerdict evaluate(UUID userId, LocalDate today) {
        FlagProperties.Momentum cfg = properties.momentum();
        LocalDate recentTo = today.minusDays(1);
        LocalDate recentFrom = recentTo.minusDays(cfg.windowDays() - 1L);
        LocalDate baselineTo = recentFrom.minusDays(1);
        LocalDate baselineFrom = baselineTo.minusDays(cfg.baselineDays() - 1L);

        // A day with no habit_day row means zero completions — here absence IS information.
        double recentAvg = dailyAverage(
            metricSeriesService.series(userId, MetricKey.HABITS_DONE, recentFrom, recentTo),
            recentFrom, recentTo);
        double baselineAvg = dailyAverage(
            metricSeriesService.series(userId, MetricKey.HABITS_DONE, baselineFrom, baselineTo),
            baselineFrom, baselineTo);

        if (baselineAvg < cfg.minBaseline()) {
            return FlagVerdict.unavailable(FlagKey.MOMENTUM_AT_RISK,
                UnavailableReason.NO_HABIT_BASELINE);
        }
        if (recentAvg > baselineAvg * (1 - cfg.dropRatio())) {
            return FlagVerdict.clear(FlagKey.MOMENTUM_AT_RISK, new FlagVerdict.ClearEvidence(
                "habits_recent_avg", recentAvg, baselineAvg * (1 - cfg.dropRatio()), null));
        }

        List<String> missedGymDays = missedPlannedGymDays(userId, recentFrom, recentTo);
        if (missedGymDays.isEmpty()) {
            return FlagVerdict.clear(FlagKey.MOMENTUM_AT_RISK, new FlagVerdict.ClearEvidence(
                "missed_gym_days", 0.0, 1.0, null));
        }
        return FlagVerdict.raised(FlagKey.MOMENTUM_AT_RISK,
            FlagPayloadEnvelope.momentumAtRisk(new FlagPayloadEnvelope.MomentumAtRisk(
                cfg.windowDays(), cfg.baselineDays(), recentAvg, baselineAvg,
                cfg.dropRatio(), cfg.minBaseline(), missedGymDays)));
    }

    /** Mean over EVERY calendar day in the window, absent days counted as 0. */
    private static double dailyAverage(Map<LocalDate, Double> series, LocalDate from, LocalDate to) {
        double sum = 0;
        int days = 0;
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            sum += series.getOrDefault(day, 0.0);
            days++;
        }
        return days == 0 ? 0 : sum / days;
    }

    /** Planned gym weekdays inside the window with no completed workout instance that day and no
     *  excused skip (serious reason, the week's free pass, advice or kímélő mód — the S1 central
     *  read, Kihagyás S2 mezo-q4xt2.2): an excused day is not a missed day. */
    private List<String> missedPlannedGymDays(UUID userId, LocalDate from, LocalDate to) {
        Set<Integer> plannedDows = gymScheduleSlotRepository
            .findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(userId).stream()
            .map(GymScheduleSlotEntity::getDayOfWeek)
            .collect(Collectors.toSet());
        if (plannedDows.isEmpty()) {
            return List.of();
        }
        Set<LocalDate> trained = Set.copyOf(workoutSessionRepository.findDoneInstanceDates(userId, from, to));
        Set<LocalDate> excused = plannedSkipService.excusedDates(userId, Kind.GYM, from, to);
        // The effective planned days (B7 K3): a session moved away leaves its day, a moved-in day is planned.
        Set<LocalDate> planned = EffectivePlanService.plannedGymDates(plannedDows, blockDays.active(userId),
            dayAdjustments.effectiveSessions(userId, from, to), from, to);
        List<String> missed = new ArrayList<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            if (planned.contains(day) && !trained.contains(day) && !excused.contains(day)) {
                missed.add(day.toString());
            }
        }
        return missed;
    }
}
