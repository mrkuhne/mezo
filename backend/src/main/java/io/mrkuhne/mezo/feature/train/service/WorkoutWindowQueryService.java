package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.config.TrainProperties;
import io.mrkuhne.mezo.feature.train.entity.GymScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.RunSessionLogEntity;
import io.mrkuhne.mezo.feature.train.entity.RunningBlockEntity;
import io.mrkuhne.mezo.feature.train.entity.RunningBlockStructure;
import io.mrkuhne.mezo.feature.train.entity.SportEventEntity;
import io.mrkuhne.mezo.feature.train.entity.SportScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.port.TrainDayAdjustmentPort.EffectiveSession;
import io.mrkuhne.mezo.feature.train.port.TrainDayAdjustmentPort;
import io.mrkuhne.mezo.feature.train.repository.GymScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import io.mrkuhne.mezo.feature.train.repository.RunningBlockRepository;
import io.mrkuhne.mezo.feature.train.repository.SportEventRepository;
import io.mrkuhne.mezo.feature.train.repository.SportScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.sport.SportWorkoutKinds;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import java.util.function.Supplier;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Resolves the workout windows for a user's given date (mezo-ta8p): the weekly schedule-slot
 * time matched by the date's weekday, its derived end, and a done signal for post-workout gating.
 * Mirrors {@link WeeklyScheduledActivityService}'s repo wiring but groups by weekday. Consumed by
 * the meal scorer (via MealService) to classify a logged meal's pre/post-workout role.
 */
@Service
@RequiredArgsConstructor
public class WorkoutWindowQueryService {

    private final GymScheduleSlotRepository gymRepo;
    private final SportScheduleSlotRepository sportRepo;
    private final SportEventRepository sportEventRepo;
    private final RunningBlockRepository runningBlockRepository;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final SportSessionRepository sportSessionRepository;
    private final RunSessionLogRepository runSessionLogRepository;
    private final WorkoutService workoutService;
    private final SportSlotSkipService sportSlotSkipService;
    // Kihagyás S1 (mezo-q4xt2.1): the gym window's label honours a gym skip too. Does NOT depend
    // on WorkoutService or WorkoutWindowQueryService — no cycle.
    private final PlannedSkipService plannedSkipService;
    private final TrainProperties props;
    private final ActivityEnergyModel activityEnergyModel;
    private final AthleteBodyPort athleteBodyPort;
    // Boop B7 K3 (mezo-r36n9.17): an accepted move / time shift / shorten re-dates and re-times the gym window and
    // the pending movement. Repository-only adapter behind it — no cycle.
    private final TrainDayAdjustmentPort dayAdjustmentPort;

    /**
     * One workout on a date: schedule start, derived end, kind, whether it was actually done, and
     * a human {@code label} naming it for prose consumers (mezo-mr4n) — the planned meso day's type
     * ("Pull") for gym, the sport for sport, the prescribed session's label for run. Null whenever
     * nothing names it; never invented. {@code planned} = a slot, an event or a block day stands behind it; false
     * = only a logged session does (mezo-r36n9.640).
     */
    public record Window(LocalTime start, LocalTime end, String kind, boolean done, String label, boolean planned) {

        public Window(LocalTime start, LocalTime end, String kind, boolean done, String label) {
            this(start, end, kind, done, label, true);
        }
    }

    /**
     * Today's sport for the Edzés day read (Boop Sport S1, mezo-r36n9.201): the date's sport windows in clock order —
     * the same resolution as every other consumer (slots + events − skips, a logged session = done).
     */
    @Transactional(readOnly = true)
    public List<io.mrkuhne.mezo.api.dto.TodaySport> sportToday(UUID userId, LocalDate date) {
        return windowsFor(userId, date).stream()
            .filter(w -> "sport".equals(w.kind()) && w.start() != null)
            .sorted(java.util.Comparator.comparing(Window::start))
            .map(w -> new io.mrkuhne.mezo.api.dto.TodaySport()
                .sport(w.label() == null ? "volleyball" : w.label())
                .time(w.start().format(java.time.format.DateTimeFormatter.ofPattern("HH:mm")))
                .durationMin(w.end() == null ? 0
                    : (int) Math.floorMod(java.time.Duration.between(w.start(), w.end()).toMinutes(), 24 * 60))
                .done(w.done()))
            .toList();
    }

    /**
     * One date's windows — delegates to the ranged {@link #windowsFor(UUID, LocalDate, LocalDate)}
     * with a one-day range (mezo-jcpt.6 F1: a hand-duplicated per-day implementation was how the
     * F2 sort-order parity bug happened — a single resolution path makes that drift structurally
     * impossible). {@code MealCoachService} and {@code MealService} are the real per-date callers;
     * they now pay one range-shaped query set sized for a single day, same as before.
     */
    @Transactional(readOnly = true)
    public List<Window> windowsFor(UUID userId, LocalDate date) {
        return windowsFor(userId, date, date).get(date);
    }

    /** One prescribed run of a day, with the clock time the block gives it and the block it comes from. */
    public record PlannedRun(LocalTime time, String label, UUID blockId, Instant plannedAt) {
    }

    /** {@link #plannedRuns} of one day. */
    @Transactional(readOnly = true)
    public List<PlannedRun> plannedRunsOn(UUID userId, LocalDate date) {
        return plannedRuns(userId, date, date).getOrDefault(date, List.of());
    }

    /**
     * The runs the active block prescribes for the dates of {@code from..to}, for a text that tells the plan. A block
     * that is over or has not begun plans nothing; a skipped run is out unless a run was logged that day after all.
     */
    @Transactional(readOnly = true)
    public Map<LocalDate, List<PlannedRun>> plannedRuns(UUID userId, LocalDate from, LocalDate to) {
        RunningBlockEntity block = runningBlockRepository
            .findByCreatedByAndStatusAndDeletedFalse(userId, "active").stream().findFirst().orElse(null);
        if (block == null) {
            return Map.of();
        }
        LocalDate first = block.getStartDate() != null && block.getStartDate().isAfter(from) ? block.getStartDate() : from;
        LocalDate last = block.getEndDate() != null && block.getEndDate().isBefore(to) ? block.getEndDate() : to;
        if (first.isAfter(last)) {
            return Map.of();
        }
        Set<LocalDate> ran = runSessionLogRepository
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, first, last).stream()
            .map(RunSessionLogEntity::getDate).collect(Collectors.toSet());
        PlannedSkipService.RunSkips skips = plannedSkipService.skippedRuns(userId, first, last);
        Map<LocalDate, List<PlannedRun>> out = new TreeMap<>();
        for (LocalDate d = first; !d.isAfter(last); d = d.plusDays(1)) {
            LocalDate date = d;
            List<PlannedRun> runs = prescribedRunSessionsOn(block, date)
                .filter(s -> ran.contains(date) || !skips.contains(date, s.key()))
                .map(s -> new PlannedRun(LocalTime.parse(s.timeOfDay()), s.label(), block.getId(), block.getCreatedAt()))
                .toList();
            if (!runs.isEmpty()) {
                out.put(date, runs);
            }
        }
        return out;
    }

    /**
     * Batched form of {@link #windowsFor(UUID, LocalDate)} — now the ONLY resolution path (mezo-
     * jcpt.6 F1) — for a whole {@code [from, to]} range: every query fires ONCE for the whole
     * range instead of once per date — the two USER-GLOBAL lookups the issue named (gym slots, the
     * active running block) plus the sport slots, the active meso's planned sessions, and the
     * three genuinely date-scoped reads (done gym instances, sport events, sport sessions, slot
     * skips), each batched with its own {@code Between}/range finder and grouped in memory per
     * date. Same days, same windows, same {@code done} signal as the single-date overload used to
     * produce calling it once per date — only the query count changes (a week read: ~14 single-date
     * calls, ~90 statements, down to ~8 total).
     */
    @Transactional(readOnly = true)
    public Map<LocalDate, List<Window>> windowsFor(UUID userId, LocalDate from, LocalDate to) {
        List<GymScheduleSlotEntity> gymSlots =
            gymRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(userId);
        Map<LocalDate, Long> gymDoneCounts = workoutSessionRepository
            .findDoneInstancesBetween(userId, from, to).stream()
            .collect(Collectors.groupingBy(WorkoutSessionEntity::getDate, Collectors.counting()));
        BlockDays block = workoutService.activeMesoDays(userId);
        List<SportScheduleSlotEntity> sportSlots =
            sportRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(userId);
        Map<LocalDate, List<SportEventEntity>> sportEventsByDate = sportEventRepo
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscTimeAsc(userId, from, to).stream()
            .collect(Collectors.groupingBy(SportEventEntity::getDate));
        Map<LocalDate, List<SportSessionEntity>> sportSessionsByDate = sportSessionRepository
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, from, to).stream()
            .collect(Collectors.groupingBy(SportSessionEntity::getDate));
        SportSlotSkipService.SportSkips skips = sportSlotSkipService.skipsBetween(userId, from, to);
        RunningBlockEntity activeBlock = runningBlockRepository
            .findByCreatedByAndStatusAndDeletedFalse(userId, "active").stream().findFirst().orElse(null);
        // Kihagyás S1 (mezo-q4xt2.1): ONE central skip read for the range — the skipped gym dates
        // and the skipped RUN occurrences (date + prescribed session key) both derive from it.
        List<PlannedSkipPolicy.Verdict> skipVerdicts = plannedSkipService.verdictsBetween(userId, from, to);
        Set<LocalDate> gymSkipDates = skipVerdicts.stream()
            .filter(v -> v.row().kind() == PlannedSkipEntity.Kind.GYM)
            .map(v -> v.row().date())
            .collect(Collectors.toSet());
        PlannedSkipService.RunSkips runSkips = PlannedSkipService.runSkipsOf(skipVerdicts, skips.protectedDates());
        Map<LocalDate, EffectiveSession> ledger = dayAdjustmentPort.effectiveSessions(userId, from, to);
        // A skipped run that was nonetheless logged that day keeps its window (the gym rule
        // `!skipped || done`) — only fetched when a run skip exists in the range at all.
        Set<LocalDate> runLoggedDates = runSkips.isEmpty() ? Set.of() : runSessionLogRepository
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, from, to).stream()
            .map(RunSessionLogEntity::getDate)
            .collect(Collectors.toSet());

        Map<LocalDate, List<Window>> result = new LinkedHashMap<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            result.put(day, windowsForDay(day, gymSlots, gymDoneCounts, block, sportSlots,
                sportEventsByDate.getOrDefault(day, List.of()),
                sportSessionsByDate.getOrDefault(day, List.of()), skips, activeBlock,
                gymSkipDates.contains(day), runSkips, runLoggedDates.contains(day), ledger.get(day)));
        }
        return result;
    }

    /** One day's windows built entirely from pre-fetched, range-batched data — no query inside
     *  this method or anything it calls; the ONE resolution path {@link #windowsFor(UUID,
     *  LocalDate, LocalDate)} applies per date in its range ({@link #windowsFor(UUID, LocalDate)}
     *  is a one-day-range call into the same method, mezo-jcpt.6 F1). */
    private List<Window> windowsForDay(LocalDate date, List<GymScheduleSlotEntity> gymSlots,
            Map<LocalDate, Long> gymDoneCounts, BlockDays block,
            List<SportScheduleSlotEntity> sportSlots, List<SportEventEntity> dayEvents,
            List<SportSessionEntity> daySessions, SportSlotSkipService.SportSkips skips,
            RunningBlockEntity activeBlock, boolean gymSkipped,
            PlannedSkipService.RunSkips runSkips, boolean runLogged, EffectiveSession ledger) {
        int dow = date.getDayOfWeek().getValue() - 1;
        List<Window> windows = new ArrayList<>();

        long doneCount = gymDoneCounts.getOrDefault(date, 0L);
        List<LocalTime> gymStarts = gymStartsOn(date, gymSlots, block, ledger, doneCount > 0);
        boolean gymDone = !gymStarts.isEmpty() && doneCount >= gymStarts.size();
        // Kihagyás S1 (mezo-q4xt2.1): a skipped gym day carries no planned label — and, when the
        // gym was not actually done that day either, no gym window AT ALL (spec §8.1.9): a
        // skipped occurrence must disappear from Fuel's pre/post-workout meal scoring exactly
        // like a skipped sport occurrence does, not just lose its label. A gym that WAS done
        // despite the skip (e.g. skip undone after logging, or logged before the skip) still
        // yields its window — never hide a real workout.
        String gymLabel = gymSkipped ? null : WorkoutService.effectiveTemplate(block, date, ledger)
            .map(WorkoutSessionEntity::getType)
            .orElse(null);
        if (!gymSkipped || gymDone) {
            int gymMinutes = gymMinutesOf(ledger);
            // trained on a day its own week rests, or one the plan moved away from: shown, but nothing planned it
            boolean gymPlanned = !gymStartsOn(date, gymSlots, block, ledger, false).isEmpty();
            gymStarts.forEach(start -> windows.add(new Window(start, start.plusMinutes(gymMinutes),
                "gym", gymDone, gymLabel, gymPlanned)));
        }

        addSportWindowsForDay(date, dow, sportSlots, dayEvents, daySessions, skips, windows);

        if (activeBlock != null) {
            addRunWindows(activeBlock, date, windows, runSkips, runLogged);
        }
        return windows;
    }

    /**
     * The date's sport windows. A LOGGED session is the primary source (spec §3.1): it carries the
     * clock time the sport was actually played plus its duration, and its existence IS the done
     * signal. The plan pool holds the weekday-matched recurring slots AND the date's one-off
     * events (mezo-e1sp) alike; each session consumes the planned occurrence {@link #planFor}
     * gives it, so on a multi-slot day only the one that was actually played reads done; the ones
     * left over still yield windows (pre-workout fuel looks forward at a plan) but not-done. A
     * session with no time and no matchable plan has no resolvable clock time → no window at
     * all, never a fabricated one.
     *
     * <p>Sourced from a range fetch's already-grouped-by-date data instead of a per-date query;
     * {@code daySessions} is sorted here by clock time — {@code
     * findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc} only orders by date, not by
     * time within a date, unlike the single-date finder it replaced. That sort order is
     * load-bearing (mezo-jcpt.6 F2): it decides which session {@link #planFor} hands the
     * unmatched plan to, which in turn decides {@code done}/label per window. A null clock time
     * (nullable column; no writer sets it today, but nothing stops a legacy/seeded row) must sort
     * LAST, matching Postgres's default {@code ORDER BY time ASC} = {@code NULLS LAST} that the
     * single-date finder relied on — {@code nullsFirst} here would silently reorder which session
     * wins the match for exactly that row.
     */
    private void addSportWindowsForDay(LocalDate date, int dow, List<SportScheduleSlotEntity> sportSlots,
            List<SportEventEntity> dayEvents, List<SportSessionEntity> daySessions,
            SportSlotSkipService.SportSkips skips, List<Window> windows) {
        List<PlannedSport> unmatched = plannedSportPool(date, dow, sportSlots, dayEvents, skips);
        List<SportSessionEntity> sessions = byTimeNullsLast(daySessions);
        for (SportSessionEntity session : sessions) {
            PlannedSport plan = planFor(unmatched, session, sessions);
            if (plan == null && SportWorkoutKinds.isWalk(session.getSport())) {
                continue; // an unplanned walk is not a workout (mezo-r36n9.547)
            }
            unmatched.remove(plan);
            String time = session.getTime() != null ? session.getTime()
                : (plan == null ? null : plan.time());
            if (time == null) {
                continue;
            }
            LocalTime start = LocalTime.parse(time);
            windows.add(new Window(start, start.plusMinutes(durationOf(session, plan)),
                "sport", true, session.getSport(), plan != null));
        }

        unmatched.forEach(s -> {
            LocalTime start = LocalTime.parse(s.time());
            windows.add(new Window(start, start.plusMinutes(s.durationMin()), "sport", false,
                s.sport()));
        });
    }

    /**
     * The date's planned-sport pool (mezo-jcpt.6 / mezo-32m82): the weekday-matched recurring
     * slots NOT skipped on this date, plus the date's one-off events — the single builder both
     * {@link #addSportWindowsForDay} and {@link #movementOn} consume, so the two can never drift
     * apart the way the F2 nulls-order parity bug happened from a hand-duplicated per-day path.
     */
    private List<PlannedSport> plannedSportPool(LocalDate date, int dow, List<SportScheduleSlotEntity> slots,
            List<SportEventEntity> events, SportSlotSkipService.SportSkips skips) {
        List<PlannedSport> pool = new ArrayList<>();
        slots.stream()
            .filter(s -> s.getDayOfWeek() == dow)
            .filter(s -> !skips.contains(dow, s.getTime(), date))
            .forEach(s -> pool.add(new PlannedSport(s.getTime(), s.getDurationMin(), s.getSport(), false)));
        events.forEach(e -> pool.add(new PlannedSport(e.getTime(), e.getDurationMin(), e.getSport(), true)));
        return pool;
    }

    /** {@code sessions} sorted by clock time, a null time sorting LAST — matching Postgres's
     *  default {@code ORDER BY time ASC} (mezo-jcpt.6 F2; see {@link #addSportWindowsForDay}'s
     *  javadoc for why nulls-first would silently reorder which session wins a plan match). */
    private static List<SportSessionEntity> byTimeNullsLast(List<SportSessionEntity> sessions) {
        return sessions.stream()
            .sorted(Comparator.comparing(SportSessionEntity::getTime,
                Comparator.nullsLast(Comparator.naturalOrder())))
            .toList();
    }

    /**
     * One date's movement (mezo-tb3s2, spec §2): the net kcal of the LOGGED sessions matched to a plan
     * ({@code plannedKcal}) and not matched ({@code extraKcal}); {@code pendingKcal} previews the date's
     * still-unlogged planned sessions at the moderate band — display only, and only for today or later.
     * {@code plannedDone} is kept for callers that only need adherence. {@code replacedKcal} is the part of
     * {@code pendingKcal} whose session an extra one already stands in for (a custom gym workout, a run logged as a
     * sport) — read by {@link #asPlanned} alone, the served preview ignores it.
     */
    public record DayMovement(boolean plannedDone, int plannedKcal, int extraKcal, int pendingKcal,
                              int replacedKcal) {
        public static final DayMovement NONE = new DayMovement(false, 0, 0, 0);

        public DayMovement(boolean plannedDone, int plannedKcal, int extraKcal, int pendingKcal) {
            this(plannedDone, plannedKcal, extraKcal, pendingKcal, 0);
        }

        /** The served Mozgás: everything logged, planned or not (M1). */
        public int movementKcal() {
            return plannedKcal + extraKcal;
        }

        /**
         * The day as planned (mezo-r36n9.146): the still-unlogged plan counted as if done. Logging a session moves
         * its share from pending to logged and a replaced one drops out, so nothing counts twice. For the weekly menu only — never the served
         * target, which rises with the log alone (M2).
         */
        public DayMovement asPlanned() {
            return new DayMovement(plannedDone, plannedKcal + pendingKcal - replacedKcal, extraKcal, 0);
        }
    }

    /**
     * The date's LOGGED movement split into planned and extra kcal, plus a display-only preview of the
     * still-unlogged plan (mezo-tb3s2, spec §2; the planned/extra split itself is mezo-32m82 §5,
     * replacing {@code hasLoggedTrainingOn} from mezo-u13jv). Every logged session credits its net
     * kcal — a session that fulfils a plan into {@code plannedKcal}, any other into {@code extraKcal};
     * a planned session that was never done credits nothing (no negative credit for a miss).
     * {@code pendingKcal} is that unlogged remainder at the moderate band (gym/run at their configured
     * default minutes, sport at the slot's duration) — computed only for today or later, and never
     * part of the served target.
     *
     * <p>Gym: a completed instance is PLANNED when it is meso-origin AND the weekday has a gym
     * slot AND fewer meso instances than slots have already been counted planned that day; every
     * other completed instance (custom origin, no slot that weekday, or beyond the slot count) is
     * EXTRA, estimated via {@link ActivityEnergyModel#netKcal}. Sport: the planned pool is built
     * exactly as {@link #addSportWindowsForDay} does (weekday slots minus skips, plus the date's
     * one-off events); each session consumes its {@link #planFor}; a match to a RECURRING slot is
     * planned, while a miss OR a match to a one-off event is extra at its own persisted (never
     * invented) kcal — the weekly base only sums recurring slots, so an event's energy was never
     * priced in (D2/D3). Events still consume their nearest match so they can't steal a slot. Run: the active block's prescribed
     * sessions on the date are filled by the date's logged runs first; any logged run beyond that
     * count is extra at its persisted kcal. {@code plannedDone} is true when ANY of the three kinds
     * matched a plan; {@code plannedKcal} sums every matched session (gym via the net model, sport and
     * run at their persisted kcal, a null kcal counting 0), {@code extraKcal} every kind's extras. The
     * athlete's rest-kcal/hour is looked up at most once, lazily, only when a gym instance or a
     * pending preview actually needs it — an unknown body contributes 0, never a fabricated estimate.
     */
    @Transactional(readOnly = true)
    public DayMovement movementOn(UUID userId, LocalDate date) {
        return movementBetween(userId, date, date).get(date);
    }

    /**
     * Batched form of {@link #movementOn} — the ONLY resolution path (the mezo-jcpt.6 F1 lesson
     * applied to movement): every source is fetched ONCE for {@code [from, to]} (gym slots, done
     * gym instances, sport slots, sport events, sport sessions, slot skips, the active running
     * block, run logs), grouped per date in memory, and each date is resolved by
     * {@link #movementForDay} with exactly the per-day rules {@link #movementOn}'s javadoc states.
     * The athlete body (rest-kcal/hour) is looked up at most once for the whole range — as of
     * {@code to}, lazily, only when an extra gym instance exists; over a multi-week range that is a
     * deliberate approximation (one body for the range, a few kcal on an extra gym day at most). Every date in the range is present in the result
     * ({@link DayMovement#NONE} when nothing moved). Callers: the Fuel week rollup and the
     * character meal-day reads (mezo-32m82 — 8 trend weeks would otherwise be ~56 single-date
     * query sets).
     */
    @Transactional(readOnly = true)
    public Map<LocalDate, DayMovement> movementBetween(UUID userId, LocalDate from, LocalDate to) {
        List<GymScheduleSlotEntity> gymSlots =
            gymRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(userId);
        Map<LocalDate, List<WorkoutSessionEntity>> doneByDate = workoutSessionRepository
            .findDoneInstancesBetween(userId, from, to).stream()
            .collect(Collectors.groupingBy(WorkoutSessionEntity::getDate));
        List<SportScheduleSlotEntity> sportSlots =
            sportRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(userId);
        Map<LocalDate, List<SportEventEntity>> eventsByDate = sportEventRepo
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscTimeAsc(userId, from, to).stream()
            .collect(Collectors.groupingBy(SportEventEntity::getDate));
        Map<LocalDate, List<SportSessionEntity>> sportSessionsByDate = sportSessionRepository
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, from, to).stream()
            .collect(Collectors.groupingBy(SportSessionEntity::getDate));
        SportSlotSkipService.SportSkips skips = sportSlotSkipService.skipsBetween(userId, from, to);
        RunningBlockEntity activeBlock = runningBlockRepository
            .findByCreatedByAndStatusAndDeletedFalse(userId, "active").stream().findFirst().orElse(null);
        Map<LocalDate, List<RunSessionLogEntity>> runsByDate = runSessionLogRepository
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, from, to).stream()
            .collect(Collectors.groupingBy(RunSessionLogEntity::getDate));
        // Kihagyás S1 (mezo-q4xt2.1) × mezo-tb3s2: the same central skip read windowsFor uses — a
        // skipped gym day / skipped prescribed run is neither logged nor pending. (Sport skips
        // already ride `skips` above: plannedSportPool drops a skipped slot.)
        List<PlannedSkipPolicy.Verdict> skipVerdicts = plannedSkipService.verdictsBetween(userId, from, to);
        Set<LocalDate> gymSkipDates = skipVerdicts.stream()
            .filter(v -> v.row().kind() == PlannedSkipEntity.Kind.GYM)
            .map(v -> v.row().date())
            .collect(Collectors.toSet());
        PlannedSkipService.RunSkips runSkips = PlannedSkipService.runSkipsOf(skipVerdicts, skips.protectedDates());
        Map<LocalDate, EffectiveSession> ledger = dayAdjustmentPort.effectiveSessions(userId, from, to);

        // Looked up at most once for the whole range, and only if a done gym instance (planned or
        // extra) or a today-or-later pending preview needs it (mezo-tb3s2).
        Supplier<BigDecimal> restKcalPerHour = new Supplier<>() {
            private boolean loaded;
            private BigDecimal value;

            @Override
            public BigDecimal get() {
                if (!loaded) {
                    value = athleteBodyPort.bodyAt(userId, to)
                        .flatMap(b -> ActivityEnergyModel.restKcalPerHour(b.bmrKcal(), b.weightKg()))
                        .orElse(null);
                    loaded = true;
                }
                return value;
            }
        };

        BlockDays block = workoutService.activeMesoDays(userId);
        Map<LocalDate, DayMovement> result = new LinkedHashMap<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            result.put(day, movementForDay(day, gymSlots, block, doneByDate.getOrDefault(day, List.of()),
                sportSlots, eventsByDate.getOrDefault(day, List.of()),
                sportSessionsByDate.getOrDefault(day, List.of()), skips, activeBlock,
                runsByDate.getOrDefault(day, List.of()), restKcalPerHour,
                gymSkipDates.contains(day), runSkips, ledger.get(day)));
        }
        return result;
    }

    /**
     * The expected net kcal of ONE planned gym session of {@code minutes} on {@code date} — exactly the per-session
     * figure {@link #movementOn}'s {@code pendingKcal} adds for an unlogged gym slot (the same energy model and the
     * same body lookup, as of {@code date}); 0 for an unknown body, never an invented estimate. Boop B7 K3 reads it to
     * say how much expected extra a moved, shortened or skipped session carries.
     */
    @Transactional(readOnly = true)
    public int plannedGymKcal(UUID userId, LocalDate date, int minutes) {
        BigDecimal rest = athleteBodyPort.bodyAt(userId, date)
            .flatMap(b -> ActivityEnergyModel.restKcalPerHour(b.bmrKcal(), b.weightKg()))
            .orElse(null);
        return activityEnergyModel.netKcal("gym", null, minutes, rest).orElse(0);
    }

    /** One date's movement from pre-fetched, range-batched data — no query in here except the lazy,
     *  range-memoized body lookup; the per-day rules are documented on {@link #movementOn}. */
    private DayMovement movementForDay(LocalDate date, List<GymScheduleSlotEntity> gymSlots, BlockDays block,
            List<WorkoutSessionEntity> doneInstances, List<SportScheduleSlotEntity> sportSlots,
            List<SportEventEntity> dayEvents, List<SportSessionEntity> daySessions,
            SportSlotSkipService.SportSkips skips, RunningBlockEntity activeBlock,
            List<RunSessionLogEntity> dayRuns, Supplier<BigDecimal> restKcalPerHour,
            boolean gymSkipped, PlannedSkipService.RunSkips runSkips, EffectiveSession ledger) {
        int dow = date.getDayOfWeek().getValue() - 1;
        boolean plannedDone = false;
        int plannedKcal = 0;
        int extraKcal = 0;

        // Gym — the ledger's moved session counts on its new day only (B7 K3).
        long gymSlotCount = gymStartsOn(date, gymSlots, block, ledger, !doneInstances.isEmpty()).size();
        long plannedGymCount = 0;
        for (WorkoutSessionEntity instance : doneInstances) {
            boolean planned = "meso".equals(instance.getOrigin()) && plannedGymCount < gymSlotCount;
            if (planned) {
                plannedGymCount++;
                plannedDone = true;
                plannedKcal += activityEnergyModel
                    .netKcal("gym", null, gymMinutes(instance), restKcalPerHour.get()).orElse(0);
                continue;
            }
            extraKcal += activityEnergyModel
                .netKcal("gym", null, gymMinutes(instance), restKcalPerHour.get()).orElse(0);
        }

        // Sport — the same planned pool + planFor consumption as addSportWindowsForDay.
        List<PlannedSport> unmatchedSport = plannedSportPool(date, dow, sportSlots, dayEvents, skips);
        long runsAsSport = 0;
        for (SportSessionEntity session : byTimeNullsLast(daySessions)) {
            PlannedSport plan = planFor(unmatchedSport, session, daySessions);
            if (plan != null) {
                unmatchedSport.remove(plan);
            }
            if (SportWorkoutKinds.isWalk(session.getSport())) {
                // It ticks a planned walk, but raises no food budget: its energy is in the day's burned kcal
                // (mezo-r36n9.547).
                plannedDone |= plan != null && !plan.oneOffEvent();
                continue;
            }
            if (plan == null && "running".equals(session.getSport())) {
                runsAsSport++;
            }
            if (plan != null && !plan.oneOffEvent()) {
                plannedDone = true;
                plannedKcal += session.getKcal() != null ? session.getKcal() : 0;
            } else {
                // No plan, OR a one-off event: the weekly base only sums RECURRING slots, so an
                // event's energy was never priced in — credit the session as extra (spec D2/D3).
                // The event still consumes its match above so it can't steal a recurring slot.
                extraKcal += session.getKcal() != null ? session.getKcal() : 0;
            }
        }

        // Run — the block's prescribed sessions on the date, filled by the date's logged runs first.
        long prescribedRunCount = activeBlock == null ? 0 : prescribedRunSessionsOn(activeBlock, date).count();
        long plannedRunCount = 0;
        for (RunSessionLogEntity run : dayRuns) {
            if (plannedRunCount < prescribedRunCount) {
                plannedRunCount++;
                plannedDone = true;
                plannedKcal += run.getKcal() != null ? run.getKcal() : 0;
            } else {
                extraKcal += run.getKcal() != null ? run.getKcal() : 0;
            }
        }

        // Pending (display only, mezo-tb3s2): today's / a future date's still-unlogged plan at the
        // moderate band. A past day's miss is simply a miss — no preview. A SKIPPED occurrence
        // (Kihagyás S1, mezo-q4xt2.1) is not pending either: a skipped gym day previews no gym, a
        // skipped prescribed run leaves the run count (a logged run on that day still credits as
        // above — never hide a real workout). Sport skips are already out of `unmatchedSport`.
        int pendingKcal = 0;
        int replacedKcal = 0;
        if (!date.isBefore(LocalDate.now())) {
            long gymLeft = gymSkipped ? 0 : Math.max(0, gymSlotCount - plannedGymCount);
            if (gymLeft > 0) {
                int gymEach = activityEnergyModel
                    .netKcal("gym", null, gymMinutesOf(ledger), restKcalPerHour.get()).orElse(0);
                pendingKcal += (int) gymLeft * gymEach;
                replacedKcal += (int) Math.min(gymLeft, doneInstances.size() - plannedGymCount) * gymEach;
            }
            for (PlannedSport left : unmatchedSport) {
                if (SportWorkoutKinds.isWalk(left.sport())) {
                    continue; // a planned walk raises no budget either
                }
                int minutes = left.durationMin() != null ? left.durationMin() : props.gymDefaultMinutes();
                pendingKcal += activityEnergyModel
                    .netKcal(left.sport(), null, minutes, restKcalPerHour.get()).orElse(0);
            }
            long unskippedRunCount = activeBlock == null ? 0 : prescribedRunSessionsOn(activeBlock, date)
                .filter(s -> !runSkips.contains(date, s.key()))
                .count();
            long runsLeft = Math.max(0, unskippedRunCount - plannedRunCount);
            if (runsLeft > 0) {
                int runEach = activityEnergyModel
                    .netKcal("run", null, props.runDefaultMinutes(), restKcalPerHour.get()).orElse(0);
                pendingKcal += (int) runsLeft * runEach;
                replacedKcal += (int) Math.min(runsLeft, runsAsSport) * runEach;
            }
        }
        // A record: value-equal to NONE when nothing moved and nothing is pending.
        return new DayMovement(plannedDone, plannedKcal, extraKcal, pendingKcal, replacedKcal);
    }

    /**
     * The date's gym start times with the day-adjustment ledger applied (Boop B7 K3, mezo-r36n9.17): a session moved
     * away leaves the date without a gym slot — unless a workout was logged that day anyway (never hide a real
     * workout); a session moved onto the date brings its plan day's slot times along; an accepted time shift moves the
     * earliest start. A weekday only the block's other week trains on has none in this week (mezo-r36n9.593), by the
     * same "unless trained" rule. Without a ledger change: the weekday's slots, exactly as before.
     */
    private static List<LocalTime> gymStartsOn(LocalDate date, List<GymScheduleSlotEntity> gymSlots, BlockDays block,
            EffectiveSession ledger, boolean doneThatDay) {
        LocalDate planDay = date;
        if (ledger != null && ledger.movedIn()) {
            // A newer block trains here too (mezo-kpe9s): the day's own slot counts first, as on any other day.
            boolean ownSlot = ledger.newerBlockTrains() && gymSlots.stream()
                .anyMatch(s -> s.getDayOfWeek() == date.getDayOfWeek().getValue() - 1);
            planDay = ownSlot ? date : ledger.movedInFrom();
        } else if (!doneThatDay && (ledger != null && ledger.movedAway() || block.restsHere(date))) {
            return List.of();
        }
        int dow = planDay.getDayOfWeek().getValue() - 1;
        List<LocalTime> starts = new ArrayList<>(gymSlots.stream()
            .filter(s -> s.getDayOfWeek() == dow)
            .map(s -> LocalTime.parse(s.getTime()))
            .sorted()
            .toList());
        if (ledger != null && ledger.time() != null && !starts.isEmpty()) {
            starts.set(0, ledger.time());
            starts.sort(Comparator.naturalOrder());
        }
        return starts;
    }

    /** A planned gym session's length: the ledger's shortened minutes, else the configured default. */
    private int gymMinutesOf(EffectiveSession ledger) {
        return ledger != null && ledger.minutes() != null ? ledger.minutes() : props.gymDefaultMinutes();
    }

    /** Minutes for an EXTRA gym instance's net-kcal estimate: derived work time when known, else
     *  the wall-clock span clamped to a sane [0, 150], else the configured default (spec §5.2). */
    private int gymMinutes(WorkoutSessionEntity instance) {
        return gymMinutes(instance, props.gymDefaultMinutes());
    }

    /** The same minutes rule, shared with {@link WorkoutEnergyService} so the ceremony's estimate and the
     *  day's food budget can never disagree about one session. */
    public static int gymMinutes(WorkoutSessionEntity instance, int defaultMinutes) {
        if (instance.getActiveSeconds() != null) {
            return instance.getActiveSeconds() / 60;
        }
        if (instance.getStartedAt() != null && instance.getFinishedAt() != null) {
            long minutes = Duration.between(instance.getStartedAt(), instance.getFinishedAt()).toMinutes();
            return (int) Math.max(0, Math.min(150, minutes));
        }
        return defaultMinutes;
    }

    /** One planned sport occurrence on the date — a weekday-matched recurring slot OR a dated one-off
     *  event ({@code oneOffEvent}); only the former is in the weekly plan base (mezo-32m82, spec §5). */
    private record PlannedSport(String time, Integer durationMin, String sport, boolean oneOffEvent) {
    }

    /** How far from a plan's start another sport may start and still be what was played instead of it. */
    private static final Duration INSTEAD_SLACK = Duration.ofHours(2);

    /**
     * The plan a logged session fulfils: the nearest one of its own sport, whatever the hour; without one, the nearest
     * other sport's plan it was played instead of, which means it started around that plan's time and the plan's own
     * sport was not logged that day (mezo-r36n9.581: skiing at noon is not the evening's volleyball). A walk
     * (mezo-r36n9.547) only fulfils a planned walk, and nothing else fulfils one.
     */
    private static PlannedSport planFor(List<PlannedSport> pool, SportSessionEntity session,
            List<SportSessionEntity> daySessions) {
        PlannedSport own = nearestPlan(pool.stream()
            .filter(p -> sameSport(p.sport(), session.getSport())).toList(), session.getTime());
        if (own != null || SportWorkoutKinds.isWalk(session.getSport())) {
            return own;
        }
        return nearestPlan(pool.stream()
            .filter(p -> !SportWorkoutKinds.isWalk(p.sport()))
            .filter(p -> daySessions.stream().noneMatch(s -> sameSport(p.sport(), s.getSport())))
            .filter(p -> session.getTime() == null || Duration.between(LocalTime.parse(session.getTime()),
                LocalTime.parse(p.time())).abs().compareTo(INSTEAD_SLACK) <= 0)
            .toList(), session.getTime());
    }

    private static boolean sameSport(String a, String b) {
        return a != null && a.equalsIgnoreCase(b);
    }

    /** The planned occurrence closest in time to {@code time} (the first when the session carries no time). */
    private static PlannedSport nearestPlan(List<PlannedSport> plans, String time) {
        if (plans.isEmpty()) {
            return null;
        }
        if (time == null) {
            return plans.getFirst();
        }
        LocalTime at = LocalTime.parse(time);
        return plans.stream()
            .min(Comparator.comparingLong(
                s -> Math.abs(Duration.between(at, LocalTime.parse(s.time())).toMinutes())))
            .orElseThrow();
    }

    /** Played duration, falling back to the planned one, then the configured default. */
    private int durationOf(SportSessionEntity session, PlannedSport plan) {
        if (session.getDurationMin() != null) {
            return session.getDurationMin();
        }
        if (plan != null && plan.durationMin() != null) {
            return plan.durationMin();
        }
        return props.gymDefaultMinutes();
    }

    /**
     * The date's prescribed run(s) in the block week CONTAINING that date (run windows are pre-only
     * in v1). The week is re-derived from {@code startDate} ({@link MesoWeeks#weekOf}) rather than
     * read off the denormalized {@code currentWeek} column, which lags (default 0 vs the 1-based
     * {@code weekNumber}) and is keyed on today, not on the queried date — the
     * {@code RunningService}/{@code GoalProjectionService} idiom (mezo-tm76).
     */
    private void addRunWindows(RunningBlockEntity block, LocalDate date, List<Window> windows,
            PlannedSkipService.RunSkips runSkips, boolean runLogged) {
        prescribedRunSessionsOn(block, date)
            // Kihagyás S1 (mezo-q4xt2.1, review I2): a skipped prescribed run disappears from the
            // windows (Fuel's pre-workout scoring) exactly like a skipped gym/sport occurrence —
            // unless a run was actually logged that day (never hide a real workout).
            .filter(s -> runLogged || !runSkips.contains(date, s.key()))
            .forEach(s -> {
            LocalTime start = LocalTime.parse(s.timeOfDay());
            windows.add(new Window(start, start.plusMinutes(props.runDefaultMinutes()),
                "run", false, s.label()));
        });
    }

    /**
     * The block's prescribed run session(s) matching {@code date}'s weekday, in the block-week
     * CONTAINING that date (see {@link #addRunWindows}'s javadoc for the week-derivation rationale).
     * Used by {@link #addRunWindows} to build the day's run windows.
     */
    private Stream<RunningBlockStructure.RunPrescribedSession> prescribedRunSessionsOn(
            RunningBlockEntity block, LocalDate date) {
        RunningBlockStructure structure = block.getStructure();
        if (structure == null || structure.weeks() == null) {
            return Stream.empty();
        }
        int dow = date.getDayOfWeek().getValue() - 1;
        int week = MesoWeeks.weekOf(block.getStartDate(), date, block.getWeeks());
        return structure.weeks().stream()
            .filter(w -> w.weekNumber() != null && w.weekNumber() == week && w.sessions() != null)
            .flatMap(w -> w.sessions().stream())
            .filter(s -> s.dayOfWeek() != null && s.dayOfWeek() == dow && s.timeOfDay() != null);
    }
}
