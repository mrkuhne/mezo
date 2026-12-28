package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.boop.port.BoopDayAdjustmentPort;
import io.mrkuhne.mezo.feature.boop.port.SeasonContextPort;
import io.mrkuhne.mezo.api.dto.CheckInResponse;
import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.api.dto.IntentionDayResponse;
import io.mrkuhne.mezo.api.dto.IntentionFocusResponse;
import io.mrkuhne.mezo.api.dto.MacroSet;
import io.mrkuhne.mezo.api.dto.MealResponse;
import io.mrkuhne.mezo.api.dto.WeightTrendPoint;
import io.mrkuhne.mezo.feature.biometrics.checkin.config.CheckInPlanProperties;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInService;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepHypnogram;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepAnchorPort;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepTargetPort;
import io.mrkuhne.mezo.feature.boop.repository.WorkoutTimeOverrideRepository;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.PatternService;
import io.mrkuhne.mezo.feature.intention.service.IntentionService;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.meal.service.dayplan.DayPlanService;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.DayPlanWindow;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.WindowState;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.LoggedMovements;
import io.mrkuhne.mezo.feature.train.service.LoggedSession;
import io.mrkuhne.mezo.feature.train.service.LoggedSessionReadPort;
import io.mrkuhne.mezo.feature.train.service.RecoveryPeriodService;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.feature.train.service.sport.SportWorkoutKinds;
import io.mrkuhne.mezo.feature.wearable.config.WearableProperties;
import io.mrkuhne.mezo.feature.wearable.entity.CalendarEventEntity;
import io.mrkuhne.mezo.feature.wearable.entity.DailyMetricEntity;
import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.feature.wearable.repository.CalendarEventRepository;
import io.mrkuhne.mezo.feature.wearable.repository.DailyMetricRepository;
import io.mrkuhne.mezo.feature.wearable.repository.WearableWorkoutRepository;
import io.mrkuhne.mezo.feature.wearable.service.BurnedEnergy;
import io.mrkuhne.mezo.feature.wearable.service.PulseBasis;
import io.mrkuhne.mezo.feature.wearable.service.WorkoutOverlap;
import io.mrkuhne.mezo.feature.wearable.service.WorkoutReconciler;
import io.mrkuhne.mezo.techcore.query.WeightTrendQuery;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.OptionalDouble;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;

/**
 * Gathers one local day for the Boop morning brief (Boop S3, mezo-r36n9.7) from the features that
 * already own the data. READ-ONLY by contract: no {@code @Transactional} here (the read-path
 * isolation rule), and it never calls {@link WorkoutService#getToday} — that one writes (closes
 * stale instances); the planned session is resolved through
 * {@link EffectivePlanService#plannedSession} (skip- and ledger-aware), as the chat context does.
 *
 * <p>The day is always the client's LOCAL date passed in — never {@code LocalDate.now()}: a brief
 * asked for at 00:30 Budapest must describe the new day although the server's UTC clock still
 * shows the old one. Instants (calendar, meals) are converted with {@code mezo.wearable.zone}.
 *
 * <p>Feature-switched beans (intention, companion patterns) are optional: without them the day
 * carries an empty intention / no observations instead of failing.
 */
@Service
@RequiredArgsConstructor
public class BoopDayAssembler {

    private static final int WEEK = 7;
    private static final int BASELINE_DAYS = 14;
    private static final int NIGHTS_WINDOW_DAYS = 60;
    /** Regeneráció (mezo-r36n9.288.21): the resting-pulse baseline window and the nights next to the last one. */
    private static final int RESTING_HISTORY_DAYS = 60;
    private static final int PREVIOUS_NIGHTS_DAYS = 6;
    private static final int MAX_OBSERVATIONS = 3;
    private static final List<String> SLOT_NAMES = List.of("morning", "midday", "afternoon", "evening");

    private final SleepLogRepository sleepLogs;
    private final SleepAnchorPort sleepAnchor;
    private final SleepTargetPort sleepTarget;
    private final DailyMetricRepository dailyMetrics;
    private final WearableWorkoutRepository wearableWorkouts;
    private final CalendarEventRepository calendarEvents;
    private final WearableProperties wearableProperties;
    private final LoggedSessionReadPort loggedSessions;
    private final WorkoutReconciler reconciler;
    private final WorkoutTimeOverrideRepository timeOverrides;
    private final FuelDayService fuelDays;
    private final DayPlanService dayPlans;
    private final CheckInPlanProperties checkInPlan;
    private final CheckInService checkIns;
    private final ObjectProvider<IntentionService> intentions;
    private final ObjectProvider<PatternService> patternService;
    private final PatternRepository patterns;
    private final RecoveryPeriodService recoveryPeriods;
    private final WeightTrendQuery weightTrend;
    /** Boop B6 Évad S2 (mezo-r36n9.16): the season's rules for the brief. */
    private final SeasonContextPort seasonContext;
    /** Boop B7 K3 (mezo-r36n9.17): the ledger's one-night bedtime, and the effective planned session. */
    private final BoopDayAdjustmentPort dayAdjustmentLedger;
    private final EffectivePlanService effectivePlan;
    /** Boop Sport S1 (mezo-r36n9.201): the one resolver of the day's sport (slots + events − skips, log = done). */
    private final WorkoutWindowQueryService workoutWindows;
    private final LoggedMovements loggedMovements;

    public BoopDay assemble(UUID user, LocalDate date) {
        ZoneId zone = ZoneId.of(wearableProperties.zone());

        // --- sleep: one read covers last night, the 7-day series, the baseline and the count
        List<SleepLogEntity> nights = sleepLogs.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(
            user, date.minusDays(NIGHTS_WINDOW_DAYS - 1L), date);
        Map<LocalDate, SleepLogEntity> nightByDate = nights.stream()
            .collect(Collectors.toMap(SleepLogEntity::getDate, Function.identity(), (newer, older) -> newer));
        BoopDay.Sleep sleep = Optional.ofNullable(nightByDate.get(date)).map(BoopDayAssembler::sleep).orElse(null);
        List<Integer> deepWeek = week(date, d -> Optional.ofNullable(nightByDate.get(d))
            .map(SleepLogEntity::getDeepMin).orElse(null));
        Double baselineDeep = baseline(date, d -> Optional.ofNullable(nightByDate.get(d))
            .map(SleepLogEntity::getDeepMin).orElse(null));
        int sleepTargetMin = sleepTarget.targetMinutes(user);

        // --- wearable day metrics: today, the 7-day resting-HR series and the 60-day baseline
        Map<LocalDate, DailyMetricEntity> metricByDate = dailyMetrics
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(user, date.minusDays(RESTING_HISTORY_DAYS), date)
            .stream()
            .collect(Collectors.toMap(DailyMetricEntity::getDate, Function.identity(), (a, b) -> b));
        DailyMetricEntity today = metricByDate.get(date);
        // One kind of pulse for the day and everything it is compared to: the resting pulse, or the night's when the
        // device writes no resting pulse (a ring, mezo-r36n9.526).
        Map<LocalDate, Integer> restingByDate = new HashMap<>();
        metricByDate.forEach((d, m) -> {
            if (m.getRestingHr() != null) {
                restingByDate.put(d, m.getRestingHr());
            }
        });
        Map<LocalDate, Integer> nightPulseByDate = new HashMap<>();
        nightByDate.forEach((d, n) -> {
            if (n.getSleepingHr() != null && !d.isBefore(date.minusDays(RESTING_HISTORY_DAYS))) {
                nightPulseByDate.put(d, n.getSleepingHr());
            }
        });
        PulseBasis.Reading pulse = PulseBasis.pick(date, restingByDate, nightPulseByDate);
        Map<LocalDate, Integer> pulseByDate = pulse.night() ? nightPulseByDate : restingByDate;
        List<Integer> restingWeek = week(date, pulseByDate::get);
        List<Integer> restingHistory = pulse.history();
        Double baselineResting = restingHistory.size() < BoopRegeneracio.MIN_PULSE_READINGS ? null
            : restingHistory.stream().mapToInt(Integer::intValue).average().orElseThrow();
        List<CheckInResponse> checkInRows = checkIns.listForDay(user, date);
        BoopDay.RegenInputs regen = new BoopDay.RegenInputs(
            known(date, PREVIOUS_NIGHTS_DAYS, d -> Optional.ofNullable(nightByDate.get(d))
                .map(n -> sleep(n).totalMin()).orElse(null)),
            restingHistory, morning(checkInRows), kimelo(user, date), pulse.night());

        Training training = training(user, date, zone);
        Map<LocalDate, List<Load>> loads = loads(user, date.minusDays(BoopDay.LOAD_HISTORY_DAYS), date, zone);

        FuelDayResponse fuel = fuelDays.getDay(user, date);
        MacroSet consumed = fuel.getConsumed();
        MacroSet targets = fuel.getTargets();

        return new BoopDay(
            date,
            sleep,
            sleepTargetMin,
            dayAdjustmentLedger.bedtime(user, date).orElseGet(() -> sleepAnchor.resolve(user).bed()),
            (int) nights.stream().map(SleepLogEntity::getDate).distinct().count(),
            deepWeek,
            restingWeek,
            baselineResting,
            baselineDeep,
            pulse.today(),
            today == null ? null : new BoopDay.HrToday(today.getMinHr(), today.getAvgHr(), today.getMaxHr()),
            today == null ? null : today.getSteps(),
            BurnedEnergy.of(today == null ? null : today.getActiveKcal(),
                WorkoutOverlap.distinct(wearableWorkouts.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(user, date, date)).stream()
                    .map(WearableWorkoutEntity::getKcal).toList()),
            training.gym(),
            yesterdayLoad(loads.getOrDefault(date.minusDays(1), List.of())),
            meals(user, date, fuel, zone),
            toInt(consumed == null ? null : consumed.getKcal()),
            toInt(targets == null ? null : targets.getKcal()),
            toInt(consumed == null ? null : consumed.getP()),
            toInt(targets == null ? null : targets.getP()),
            toInt(consumed == null ? null : consumed.getC()),
            toInt(consumed == null ? null : consumed.getF()),
            checkins(checkInRows),
            intention(user, date),
            observations(user),
            calendar(user, date, zone),
            weight(user, date),
            recovery(user, date),
            seasonContext.render(user, date),
            training.sport(),
            loadItems(loads, date),
            loadHistory(loads, metricByDate, date),
            regen,
            new BoopDay.Movements(loggedMovements.day(user, date), loggedMovements.day(user, date.minusDays(1))));
    }

    // ------------------------------------------------------------------ sleep

    private static BoopDay.Sleep sleep(SleepLogEntity n) {
        int total = n.getDurationH() != null
            ? n.getDurationH().multiply(BigDecimal.valueOf(60)).setScale(0, RoundingMode.HALF_UP).intValue()
            : sumOrZero(n.getLightMin(), n.getRemMin(), n.getDeepMin());
        return new BoopDay.Sleep(n.getId(), n.getBedtime(), n.getWakeup(), total, n.getDeepMin(), n.getRemMin(),
            n.getLightMin(), n.getAwakeMin(), n.getQuality(), hypnogram(n.getHypnogram()), n.getSleepingHr());
    }

    /** Runs of equal stage letters → segments (0 awake, 1 REM, 2 light, 3 deep), minutes = bucket × run. */
    static List<BoopDay.Segment> hypnogram(SleepHypnogram h) {
        if (h == null || h.stages() == null || h.stages().isEmpty() || h.bucketMin() == null) {
            return List.of();
        }
        List<BoopDay.Segment> out = new ArrayList<>();
        String s = h.stages();
        int i = 0;
        while (i < s.length()) {
            char c = s.charAt(i);
            int j = i;
            while (j < s.length() && s.charAt(j) == c) {
                j++;
            }
            int stage = switch (c) {
                case 'A' -> 0;
                case 'R' -> 1;
                case 'L' -> 2;
                case 'D' -> 3;
                default -> -1;
            };
            if (stage >= 0) {
                out.add(new BoopDay.Segment(stage, (j - i) * h.bucketMin()));
            }
            i = j;
        }
        return List.copyOf(out);
    }

    // ------------------------------------------------------------------ series helpers

    /** {@code date-6 … date}, oldest first; nulls kept (an unmodifiable list may not hold null). */
    private static List<Integer> week(LocalDate date, Function<LocalDate, Integer> value) {
        Integer[] out = new Integer[WEEK];
        for (int i = 0; i < WEEK; i++) {
            out[i] = value.apply(date.minusDays(WEEK - 1L - i));
        }
        return Arrays.asList(out);
    }

    /** Mean over {@code date-14 … date-1} of the non-null values; null when there are none. */
    private static Double baseline(LocalDate date, Function<LocalDate, Integer> value) {
        OptionalDouble avg = date.minusDays(BASELINE_DAYS).datesUntil(date)
            .map(value).filter(Objects::nonNull).mapToInt(Integer::intValue).average();
        return avg.isPresent() ? avg.getAsDouble() : null;
    }

    /** The known, real (above 0) values of the {@code days} days before {@code date}, oldest first. */
    private static List<Integer> known(LocalDate date, int days, Function<LocalDate, Integer> value) {
        return date.minusDays(days).datesUntil(date).map(value).filter(v -> v != null && v > 0).toList();
    }

    /** The answers of the day's first slot when it is done; later slots never move Regeneráció. */
    private BoopDay.Morning morning(List<CheckInResponse> rows) {
        String slot = checkInPlan.slots().keySet().stream().sorted().findFirst().orElse(null);
        return rows.stream().filter(r -> r.getSlotTime().equals(slot) && "done".equals(r.getState())).findFirst()
            .map(r -> new BoopDay.Morning(r.getRested(), r.getEnergy(), r.getSoreness(), r.getStress(), r.getPain(),
                r.getPainIntensity()))
            .orElse(null);
    }

    /** A day released for training still counts: choosing to train does not end an illness. */
    private BoopDay.Kimelo kimelo(UUID user, LocalDate date) {
        RecoveryPeriodEntity period = recoveryPeriods.fuelDays(user, date, date).get(date);
        if (period == null) {
            return null;
        }
        return switch (period.getCategory()) {
            case ILLNESS, STOMACH -> BoopDay.Kimelo.BETEG;
            default -> BoopDay.Kimelo.EGYEB;
        };
    }

    // ------------------------------------------------------------------ training

    /** The planned session of the day (override applied); null on a rest day. Also the 404 check of
     *  {@link SessionTimeService}. */
    BoopDay.Session session(UUID user, LocalDate date) {
        // The effective plan (B7 K3): a moved session on its new day at its plan day's slot time; the ledger's time
        // shift wins over the older one-day override (both read, no migration); sets / minutes follow lighten /
        // shorten on top of the per-date lighten overlay — the same helper the chat context uses.
        Optional<EffectivePlanService.PlannedSession> planned = effectivePlan.plannedSession(user, date);
        if (planned.isEmpty()) {
            return null;
        }
        EffectivePlanService.PlannedSession p = planned.get();
        List<BoopDay.Exercise> lines = p.exercises().stream()
            .map(e -> new BoopDay.Exercise(e.getName(), p.sets(e)))
            .toList();
        LocalTime time = p.time(timeOverrides.findByCreatedByAndDate(user, date).map(o -> o.getTime()));
        return new BoopDay.Session(p.template().getType(), time, p.plannedTime(), p.minutes(), lines);
    }

    /** Minimum wearable workout length that counts as the planned session being done. */
    private static final int MIN_DONE_MINUTES = 20;
    /** A wearable workout counts when it overlaps the planned window widened by this much each side. */
    private static final Duration DONE_WINDOW_SLACK = Duration.ofHours(2);
    private static final int DEFAULT_SESSION_MINUTES = 60;

    /** The day's two training layers — gym and sport — each ticked only by its own kind. */
    private record Training(BoopDay.Session gym, List<BoopDay.Sport> sport) {}

    private Training training(UUID user, LocalDate date, ZoneId zone) {
        List<LoggedSession> logged = loggedSessions.loggedSessions(user, date, date, zone);
        // one session a ring also recorded is one workout: its copy must not tick a second slot
        List<WearableWorkoutEntity> workouts = WorkoutOverlap.distinct(wearableWorkouts
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(user, date, date));
        BoopDay.Session planned = session(user, date);
        // One Health workout ticks one occurrence at most, across both layers (gym first, then sport in clock order).
        java.util.Set<WearableWorkoutEntity> used = new java.util.HashSet<>();
        BoopDay.Session gym = planned == null ? null : markGymDone(planned, logged, workouts, used, date, zone);
        return new Training(gym, sport(user, date, workouts, used, zone));
    }

    /**
     * Gym done = a gym instance finished today (the owner's log is the truth); else a strength Health workout of
     * at least {@value #MIN_DONE_MINUTES} minutes overlapping the planned window ±2 h. A sport log or a sport workout
     * never ticks the gym (Boop Sport S1, mezo-r36n9.201 — the two layers). Minutes and average HR come from the
     * workout matched to the gym log (or the window match) when there is one; otherwise the log's own minutes.
     */
    private BoopDay.Session markGymDone(BoopDay.Session planned, List<LoggedSession> allLogged,
                                        List<WearableWorkoutEntity> workouts,
                                        java.util.Set<WearableWorkoutEntity> used, LocalDate date, ZoneId zone) {
        List<LoggedSession> logged = allLogged.stream().filter(l -> l.kind() == LoggedSession.Kind.GYM).toList();
        if (!logged.isEmpty()) {
            for (WearableWorkoutEntity w : workouts) {
                boolean matches = reconciler.match(health(w), logged).isPresent();
                if (matches && workoutMinutes(w) > 0) {
                    used.add(w);
                    return planned.withDone(workoutMinutes(w), w.getAvgHr());
                }
            }
            int loggedMinutes = logged.stream().mapToInt(LoggedSession::minutes).max().orElse(0);
            return planned.withDone(loggedMinutes > 0 ? loggedMinutes : null, null);
        }
        if (planned.time() == null) {
            return planned; // no planned window → nothing to overlap
        }
        return windowMatch(workouts, date, planned.time(), planned.minutes(), zone,
                w -> SportWorkoutKinds.isGym(w.getActivityType()))
            .map(w -> {
                used.add(w);
                return planned.withDone(workoutMinutes(w), w.getAvgHr());
            })
            .orElse(planned);
    }

    /**
     * The day's sport occurrences in clock order. Logged = done (the resolver already pairs each log with the
     * nearest plan); a not-logged occurrence turns done on that sport's own Health workout of at least
     * {@value #MIN_DONE_MINUTES} minutes overlapping it ±2 h. A gym workout never ticks a sport.
     */
    private List<BoopDay.Sport> sport(UUID user, LocalDate date, List<WearableWorkoutEntity> workouts,
                                      java.util.Set<WearableWorkoutEntity> used, ZoneId zone) {
        List<BoopDay.Sport> out = new ArrayList<>();
        for (WorkoutWindowQueryService.Window w : workoutWindows.windowsFor(user, date)) {
            if (!"sport".equals(w.kind()) || w.start() == null) {
                continue;
            }
            String kind = w.label() == null ? "volleyball" : w.label();
            Integer minutes = w.end() == null ? null : spanMinutes(w.start(), w.end());
            BoopDay.Sport planned = new BoopDay.Sport(kind, w.start(), minutes);
            // The sport's own Health workout around this occurrence — claimed, so it never ticks a second one.
            Optional<WearableWorkoutEntity> match = windowMatch(workouts, date, w.start(), minutes, zone,
                x -> !used.contains(x) && SportWorkoutKinds.fitsSport(x.getActivityType(), kind));
            match.ifPresent(used::add);
            if (match.isPresent()) {
                out.add(planned.withDone(workoutMinutes(match.get()), match.get().getAvgHr()));
            } else {
                out.add(w.done() ? planned.withDone(minutes, null) : planned);
            }
        }
        out.sort(java.util.Comparator.comparing(BoopDay.Sport::time));
        return List.copyOf(out);
    }

    /** The longest workout passing {@code fits}, at least {@value #MIN_DONE_MINUTES} minutes, overlapping
     *  {@code start … start + minutes} widened by 2 h each side. */
    private static Optional<WearableWorkoutEntity> windowMatch(List<WearableWorkoutEntity> workouts, LocalDate date,
            LocalTime start, Integer minutes, ZoneId zone, java.util.function.Predicate<WearableWorkoutEntity> fits) {
        Instant from = date.atTime(start).atZone(zone).toInstant().minus(DONE_WINDOW_SLACK);
        int planMinutes = minutes == null || minutes <= 0 ? DEFAULT_SESSION_MINUTES : minutes;
        Instant to = date.atTime(start).atZone(zone).toInstant()
            .plus(Duration.ofMinutes(planMinutes)).plus(DONE_WINDOW_SLACK);
        return workouts.stream()
            .filter(w -> fits.test(w) && workoutMinutes(w) >= MIN_DONE_MINUTES
                && w.getStartAt().isBefore(to) && w.getEndAt().isAfter(from))
            .max(java.util.Comparator.comparingInt(BoopDayAssembler::workoutMinutes));
    }

    /** Minutes from start to end on a clock; a session crossing midnight wraps (22:30 → 00:00 = 90). */
    private static int spanMinutes(LocalTime start, LocalTime end) {
        long m = Duration.between(start, end).toMinutes();
        return (int) (m < 0 ? m + 24 * 60 : m);
    }

    private static WorkoutReconciler.HealthWorkout health(WearableWorkoutEntity w) {
        return new WorkoutReconciler.HealthWorkout(w.getActivityType(), w.getStartAt(), w.getEndAt(), w.getKcal(),
            w.getAvgHr());
    }

    private static int workoutMinutes(WearableWorkoutEntity w) {
        return w.getStartAt() != null && w.getEndAt() != null && w.getEndAt().isAfter(w.getStartAt())
            ? (int) Duration.between(w.getStartAt(), w.getEndAt()).toMinutes() : 0;
    }

    /** Yesterday's training load: the sum of yesterday's sessions (each real session once). */
    private static BoopDay.WorkoutLoad yesterdayLoad(List<Load> yesterday) {
        return new BoopDay.WorkoutLoad(yesterday.stream().mapToInt(l -> l.item().minutes()).sum(),
            yesterday.stream().mapToInt(Load::kcal).sum());
    }

    /** A day's training sessions for the Terhelés score (mezo-r36n9.288.2). */
    private static List<BoopDay.LoadItem> loadItems(Map<LocalDate, List<Load>> loads, LocalDate date) {
        return loads.getOrDefault(date, List.of()).stream().map(Load::item).toList();
    }

    /** The days before {@code date}, oldest first, for the personal scale and the weekly label (mezo-r36n9.288.20). */
    private static List<BoopDay.DayLoad> loadHistory(Map<LocalDate, List<Load>> loads,
            Map<LocalDate, DailyMetricEntity> metrics, LocalDate date) {
        return date.minusDays(BoopDay.LOAD_HISTORY_DAYS).datesUntil(date).map(d -> {
            DailyMetricEntity m = metrics.get(d);
            return new BoopDay.DayLoad(d, loadItems(loads, d), m == null ? null : m.getSteps(),
                m == null ? null : m.getActiveKcal());
        }).toList();
    }

    private record Load(BoopDay.LoadItem item, int kcal) {}

    private static boolean fits(WearableWorkoutEntity w, LoggedSession l) {
        return l.kind() == LoggedSession.Kind.GYM ? SportWorkoutKinds.isGym(w.getActivityType())
            : SportWorkoutKinds.fitsSport(w.getActivityType(), l.sport());
    }

    /**
     * Each day's training load in {@code [from, to]}, each real session counted ONCE; a day without one has no entry. The owner's logged gym / sport
     * sessions are the truth; a live Health workout that {@link WorkoutReconciler} matches to one
     * of them is not an extra load — it only lends minutes / kcal where the log has none. Health
     * workouts with no logged counterpart (a run, a Watch-only workout) count as they are (no effort value, their
     * kcal stands in for it).
     */
    private Map<LocalDate, List<Load>> loads(UUID user, LocalDate from, LocalDate to, ZoneId zone) {
        Map<LocalDate, List<LoggedSession>> logged = loggedSessions.loggedSessionsByDay(user, from, to, zone);
        Map<LocalDate, List<WearableWorkoutEntity>> workouts = WorkoutOverlap
            .distinct(wearableWorkouts.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(user, from, to)).stream()
            .collect(Collectors.groupingBy(WearableWorkoutEntity::getDate));
        return from.datesUntil(to.plusDays(1))
            .filter(d -> logged.containsKey(d) || workouts.containsKey(d))
            .collect(Collectors.toMap(Function.identity(),
                d -> dayLoads(logged.getOrDefault(d, List.of()), workouts.getOrDefault(d, List.of()))));
    }

    private List<Load> dayLoads(List<LoggedSession> logged, List<WearableWorkoutEntity> workouts) {
        Map<UUID, Integer> lentMinutes = new HashMap<>();
        Map<UUID, Integer> lentKcal = new HashMap<>();
        List<Load> out = new ArrayList<>();
        for (WearableWorkoutEntity w : workouts) {
            int wMinutes = workoutMinutes(w);
            int wKcal = w.getKcal() == null ? 0 : w.getKcal();
            Optional<LoggedSession> match = reconciler.match(health(w), logged);
            if (match.isEmpty()) {
                // A log without a clock time never matches by overlap; the same-kind workout of that day is
                // that session, not a second one (final review, mezo-r36n9.288.2).
                match = logged.stream()
                    .filter(l -> l.start() == null && !lentMinutes.containsKey(l.id()) && fits(w, l))
                    .findFirst();
            }
            if (match.isPresent()) {
                lentMinutes.merge(match.get().id(), wMinutes, Math::max);
                lentKcal.merge(match.get().id(), wKcal, Integer::sum);
            } else {
                out.add(new Load(new BoopDay.LoadItem(
                    SportWorkoutKinds.isGym(w.getActivityType()) ? "strength"
                        : "walking".equalsIgnoreCase(w.getActivityType()) ? "walk" : "health", wMinutes, null, null,
                    w.getKcal()), wKcal));
            }
        }
        for (LoggedSession s : logged) {
            int minutes = s.minutes() > 0 ? s.minutes() : lentMinutes.getOrDefault(s.id(), 0);
            int kcal = s.kcal() != null ? s.kcal() : lentKcal.getOrDefault(s.id(), 0);
            String kind = s.kind() == LoggedSession.Kind.GYM ? "gym"
                : SportWorkoutKinds.isWalk(s.sport()) ? "walk" : "sport"; // a logged walk scores like a recorded one
            out.add(new Load(new BoopDay.LoadItem(kind, minutes, s.rpe(), s.sets(), kcal > 0 ? kcal : null), kcal));
        }
        return out;
    }

    // ------------------------------------------------------------------ fuel

    /**
     * The day's meals: every LOGGED one, plus the day plan's still-open windows as
     * {@code logged = false} (Boop B4, mezo-r36n9.14). Before that the list held logged rows only,
     * which left {@link RuleVerdicts}'s "next unlogged meal" branch unreachable. Clock order, rows
     * without a time last.
     */
    private List<BoopDay.Meal> meals(UUID user, LocalDate date, FuelDayResponse fuel, ZoneId zone) {
        List<BoopDay.Meal> out = new ArrayList<>();
        if (fuel.getMeals() != null) {
            // Boop's meal rules see meals only: a drink (mezo-r36n9.160) is neither the last meal nor an unlogged one.
            fuel.getMeals().stream().filter(m -> !"drink".equals(m.getSlot())).forEach(m -> out.add(meal(m, zone)));
        }
        for (DayPlanWindow w : dayPlans.plan(user, date).windows()) {
            if (w.state() == WindowState.DONE || w.state() == WindowState.SKIPPED) {
                continue;
            }
            out.add(new BoopDay.Meal(w.from(), w.label(), w.slot().wire(),
                w.budget() == null ? 0 : w.budget().kcal(), w.budget() == null ? 0 : w.budget().p(), false));
        }
        out.sort(java.util.Comparator.comparing(BoopDay.Meal::time,
            java.util.Comparator.nullsLast(java.util.Comparator.naturalOrder())));
        return List.copyOf(out);
    }

    private static BoopDay.Meal meal(MealResponse m, ZoneId zone) {
        LocalTime time = m.getLoggedAt() == null ? null
            : m.getLoggedAt().atZoneSameInstant(zone).toLocalTime().truncatedTo(ChronoUnit.MINUTES);
        String title = m.getTitle() == null || m.getTitle().isBlank() ? m.getSlot() : m.getTitle();
        return new BoopDay.Meal(time, title, m.getSlot(),
            toInt(m.getMacros() == null ? null : m.getMacros().getKcal()),
            toInt(m.getMacros() == null ? null : m.getMacros().getP()),
            true);
    }

    // ------------------------------------------------------------------ check-ins, intention, observations

    /** The configured slot times in clock order, mapped to morning/midday/afternoon/evening. */
    private List<BoopDay.Checkin> checkins(List<CheckInResponse> rows) {
        Map<String, CheckInResponse> bySlot = rows.stream()
            .collect(Collectors.toMap(CheckInResponse::getSlotTime, Function.identity(), (a, b) -> b));
        List<String> times = checkInPlan.slots().keySet().stream().sorted().toList();
        List<BoopDay.Checkin> out = new ArrayList<>();
        for (int i = 0; i < times.size() && i < SLOT_NAMES.size(); i++) {
            CheckInResponse row = bySlot.get(times.get(i));
            boolean done = row != null && "done".equals(row.getState());
            out.add(new BoopDay.Checkin(SLOT_NAMES.get(i), LocalTime.parse(times.get(i)), done,
                done ? summary(row) : null));
        }
        return List.copyOf(out);
    }

    private static String summary(CheckInResponse row) {
        List<String> parts = new ArrayList<>();
        if (row.getEnergy() != null) {
            parts.add("energia " + row.getEnergy());
        }
        if (row.getMood() != null) {
            parts.add("hangulat " + row.getMood());
        }
        if (row.getStress() != null) {
            parts.add("stressz " + row.getStress());
        }
        return parts.isEmpty() ? null : String.join(" · ", parts);
    }

    private BoopDay.Intention intention(UUID user, LocalDate date) {
        IntentionService service = intentions.getIfAvailable();
        if (service == null) {
            return new BoopDay.Intention(null, List.of());
        }
        IntentionDayResponse day = service.getDay(user, date);
        List<String> foci = day.getFoci() == null ? List.of()
            : day.getFoci().stream().map(IntentionFocusResponse::getText).toList();
        return new BoopDay.Intention(day.getCreed(), foci);
    }

    /**
     * Patterns still {@code proposed} — the ones the owner has not decided on yet, all accepted by
     * {@code decidePattern} — newest detection first. Only while the companion (which owns that
     * endpoint) is on. lead = the pattern's title; it has no separate key clause, so bold and tail
     * stay empty. strength = belief, else confidence, else |r|, scaled to 0..5.
     */
    private List<BoopDay.Observation> observations(UUID user) {
        if (patternService.getIfAvailable() == null) {
            return List.of();
        }
        return patterns.findByCreatedByAndStatusAndDeletedFalseOrderByLastDetectedAtDesc(
                user, PatternEntity.STATUS_PROPOSED).stream()
            .limit(MAX_OBSERVATIONS)
            .map(p -> new BoopDay.Observation(p.getId().toString(), p.getTitle(), "", "", strength(p)))
            .toList();
    }

    private static int strength(PatternEntity p) {
        BigDecimal signal = p.getBelief() != null ? p.getBelief()
            : p.getConfidence() != null ? p.getConfidence()
            : p.getR() != null ? p.getR().abs() : null;
        if (signal == null) {
            return 0;
        }
        return Math.clamp(Math.round(signal.doubleValue() * 5), 0, 5);
    }

    // ------------------------------------------------------------------ calendar

    private BoopDay.Calendar calendar(UUID user, LocalDate date, ZoneId zone) {
        List<CalendarEventEntity> events = calendarEvents.findByCreatedByAndDeletedFalseAndDateOrderByStartAt(user, date);
        boolean[] busy = new boolean[BoopDay.BUSY_SLOTS];
        LocalDateTime windowStart = date.atTime(BoopDay.BUSY_FROM);
        List<BoopDay.CalendarItem> items = new ArrayList<>();
        for (CalendarEventEntity e : events) {
            if (e.isAllDay() || e.getStartAt() == null || e.getEndAt() == null) {
                items.add(new BoopDay.CalendarItem(e.getTitle(), null, null, true));
                continue;
            }
            LocalDateTime start = LocalDateTime.ofInstant(e.getStartAt(), zone);
            LocalDateTime end = LocalDateTime.ofInstant(e.getEndAt(), zone);
            items.add(new BoopDay.CalendarItem(e.getTitle(), start.toLocalTime(), end.toLocalTime(), false));
            for (int i = 0; i < BoopDay.BUSY_SLOTS; i++) {
                LocalDateTime slotStart = windowStart.plusMinutes((long) i * BoopDay.SLOT_MINUTES);
                LocalDateTime slotEnd = slotStart.plusMinutes(BoopDay.SLOT_MINUTES);
                if (start.isBefore(slotEnd) && end.isAfter(slotStart)) {
                    busy[i] = true;
                }
            }
        }
        List<Boolean> flags = new ArrayList<>(BoopDay.BUSY_SLOTS);
        for (boolean b : busy) {
            flags.add(b);
        }
        return new BoopDay.Calendar(events.size(), List.copyOf(flags), List.copyOf(items));
    }

    // ------------------------------------------------------------------ weight, recovery

    /** The latest weigh-in on/before {@code date} and the EWMA at that point (causal, so later
     *  weigh-ins do not move it); null without one. */
    private BoopDay.Weight weight(UUID user, LocalDate date) {
        var trend = weightTrend.computeTrend(user);
        if (trend.getEwmaSeries() == null) {
            return null;
        }
        WeightTrendPoint point = trend.getEwmaSeries().stream()
            .filter(p -> p.getDate() != null && !p.getDate().isAfter(date))
            .reduce((a, b) -> b).orElse(null);
        if (point == null || point.getTrendKg() == null) {
            return null;
        }
        BigDecimal kg = weightTrend.dailyMeanWeightKg(user, point.getDate(), point.getDate()).get(point.getDate());
        if (kg == null) {
            return null;
        }
        return new BoopDay.Weight(kg.doubleValue(), point.getTrendKg().doubleValue());
    }

    /** The kímélő period protecting {@code date} (released days excluded), as label + day index. */
    private BoopDay.Recovery recovery(UUID user, LocalDate date) {
        RecoveryPeriodEntity period = recoveryPeriods.protectedDays(user, date, date).get(date);
        if (period == null) {
            return null;
        }
        int day = (int) ChronoUnit.DAYS.between(period.getStartDate(), date) + 1;
        return new BoopDay.Recovery(reasonLabel(period.getCategory()), day);
    }

    /** Same labels as the companion snapshot's kímélő line. */
    private static String reasonLabel(PlannedSkipEntity.Reason category) {
        return switch (category) {
            case ILLNESS -> "Beteg";
            case STOMACH -> "Gyomorrontás";
            case INJURY -> "Sérülés";
            case TRAVEL -> "Úton";
            default -> "Pihenés";
        };
    }

    // ------------------------------------------------------------------ numbers

    private static int toInt(BigDecimal v) {
        return v == null ? 0 : v.setScale(0, RoundingMode.HALF_UP).intValue();
    }

    private static int sumOrZero(Integer... values) {
        int sum = 0;
        for (Integer v : values) {
            sum += v == null ? 0 : v;
        }
        return sum;
    }
}
