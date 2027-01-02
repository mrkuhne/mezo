package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.api.dto.FuelDayEnergy;
import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.api.dto.FuelDayRollup;
import io.mrkuhne.mezo.api.dto.FuelWeekResponse;
import io.mrkuhne.mezo.api.dto.MacroSet;
import io.mrkuhne.mezo.api.dto.Macros;
import io.mrkuhne.mezo.api.dto.MealResponse;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.goal.repository.GoalRepository;
import io.mrkuhne.mezo.feature.nutrition.config.NutritionTargetsProperties;
import io.mrkuhne.mezo.feature.nutrition.port.NutritionModePort;
import io.mrkuhne.mezo.feature.nutrition.service.DailyTargets;
import io.mrkuhne.mezo.feature.nutrition.service.NutritionMode;
import io.mrkuhne.mezo.feature.nutrition.service.DayContext;
import io.mrkuhne.mezo.feature.nutrition.service.DayTargetProjector;
import io.mrkuhne.mezo.feature.nutrition.service.DietPreferencesResolver;
import io.mrkuhne.mezo.feature.nutrition.service.EnergyBase;
import io.mrkuhne.mezo.feature.nutrition.service.PersonalNutritionFallback;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemEntity;
import io.mrkuhne.mezo.feature.meal.mapper.MealMapper;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipPolicy;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import io.mrkuhne.mezo.feature.train.service.RecoveryFuelMode;
import io.mrkuhne.mezo.feature.train.service.RecoveryPeriodService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Supplier;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Assembles {@link FuelDayResponse} for the Fuel-day MacroHero: {@code targets} come from the
 * active goal's prescribed recept when one covers the date — kcal + protein + carbs + fat from the
 * {@link GoalPrescriptionJson} segment of that date's goal-week (mezo-najo; the recept IS the
 * TDEE + training + deficit prescription; carbs/fat since mezo-xwgb) — falling back to the
 * config-driven {@link NutritionTargetsProperties} per field when there is no active/evaluated
 * goal, no covering segment, or the segment predates the carbs/fat split. Water is never
 * prescribed by the goal; it always comes from {@link DietPreferencesResolver} (the saved
 * preference row, or its config ghost when none exists). {@code consumed}
 * = Σ the day's meal macros; {@code water} consumed is the real Σ of the day's water-log entries
 * (via {@link WaterLogService}); no meal carries water in v1.
 *
 * <p>The served target (mezo-tb3s2, spec §2) is projected by {@link DayTargetProjector} from
 * {@link WorkoutWindowQueryService#movementOn}: base (BMR × NEAT) + every LOGGED session's net kcal
 * (planned and unplanned alike — the plan alone never raises it) + the goal's daily balance, floored
 * at the goal snapshot's BMR. There is no day-type pick; a legacy {@code trainingDayKcal} /
 * {@code restDayKcal} split is ignored. Today's still-unlogged plan rides along as the display-only
 * {@code pendingMovementKcal}. Every kcal delta lands in carbs (ISSN), derived at serve time and never
 * stored. The equation (Alap + Mozgás + Célod = target) rides along as the nullable
 * {@link FuelDayEnergy} on both the day and the week rollup.
 */
@Service
@RequiredArgsConstructor
public class FuelDayService {

    private final MealRepository mealRepository;
    private final MealMapper mapper;
    private final NutritionTargetsProperties targets;
    private final WaterLogService waterLogService;
    private final GoalRepository goalRepository;
    private final DietPreferencesResolver dietPreferences;
    private final WeightLogRepository weightLogRepository;
    private final WorkoutWindowQueryService workoutWindowQueryService;
    private final RecoveryPeriodService recoveryPeriods;
    private final PlannedSkipService plannedSkips;
    private final PersonalNutritionFallback personalFallback;
    private final NutritionModePort nutritionModes;

    // Annotated by exception: the meal mapper walks LAZY items with open-in-view false (spring_patterns.md).
    @Transactional(readOnly = true)
    public FuelDayResponse getDay(UUID userId, LocalDate date) {
        List<MealResponse> meals = mealRepository
            .findByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(userId, date).stream()
            .map(mapper::toResponse)
            .toList();
        int water = waterLogService.sumForDay(userId, date);
        int waterMl = dietPreferences.resolve(userId).waterMl();
        RecoveryPeriodEntity period = recoveryPeriods.fuelDays(userId, date, date).get(date);
        RecoveryFuelMode mode = modeOf(period);
        DailyTargets t = project(activeGoal(userId), date,
            () -> workoutWindowQueryService.movementOn(userId, date), mode == RecoveryFuelMode.MAINTENANCE,
            () -> personalFallback.forUser(userId), nutritionModes.modeOf(userId));
        return FuelDayResponse.builder()
            .date(date)
            .targets(targetSet(t, waterMl))
            .energy(energy(t))
            .consumed(consumed(meals, water))
            .meals(meals)
            .fuelMode(mode == null ? null : FuelDayResponse.FuelModeEnum.fromValue(mode.name()))
            .recoveryCategory(period == null ? null
                : FuelDayResponse.RecoveryCategoryEnum.fromValue(period.getCategory().name()))
            .recoveryDay(recoveryDay(period, date))
            .skippedKcal(skippedKcal(mode, stillSkipped(userId, date, plannedSkips.mealSkipsOn(userId, date)), t))
            .build();
    }

    /**
     * Seven-day rollup {@code start..start+6} — per-day targets (the goal recept is week-segmented,
     * so a segment boundary can fall inside the rendered week) + consumed Σ, no meal bodies. Feeds
     * the Terv weekly stats (kcal avg / protein-hit days), the week-centric Fuel Napló page and the
     * Insights Weekly review (Phase-2 roadmap D′).
     *
     * <p>The week's movement (planned-done pick + unplanned extra kcal per day) is read ONCE via
     * {@link WorkoutWindowQueryService#movementBetween} — the same per-day rules as
     * {@link WorkoutWindowQueryService#movementOn}, one batched query set instead of seven.
     *
     * <p>The two week-level scalars (mezo-d20.7.2) are DERIVED AT READ, not stored: Fuel has no
     * per-week row to hang them on, and both are pure functions of already-persisted data
     * ({@code meal.score} — itself the denormalized scalar of the score envelope, ADR 0006 §4 — and
     * {@code weight_log}). A new week table would be a cache with an invalidation duty (every meal
     * edit / delete / re-score and every weigh-in would have to write through) and no new
     * information, so it is deliberately NOT introduced. Both are NULLABLE: an unscored week and a
     * weigh-in-less week return {@code null}, never a 0-as-a-fake.
     */
    @Transactional(readOnly = true)
    public FuelWeekResponse getWeek(UUID userId, LocalDate start) {
        GoalEntity goal = activeGoal(userId);
        // Resolve preferences ONCE for the whole week, not per day (7 identical queries otherwise).
        int waterMl = dietPreferences.resolve(userId).waterMl();
        LocalDate end = start.plusDays(6);
        // ONE batched movement read for the whole week, fetched lazily — only if some day's segment
        // actually needs it (the config path pays nothing).
        Supplier<Map<LocalDate, WorkoutWindowQueryService.DayMovement>> weekMovement =
            memoize(() -> workoutWindowQueryService.movementBetween(userId, start, end));
        // ONE read each for the week's recovery days and meal skips (no per-day query).
        Map<LocalDate, RecoveryPeriodEntity> weekPeriods = recoveryPeriods.fuelDays(userId, start, end);
        Map<LocalDate, List<PlannedSkipPolicy.Row>> weekSkips = plannedSkips.mealSkipsBetween(userId, start, end);
        // The user's own no-goal targets, derived at most once per week read (mezo-r36n9.312).
        Supplier<NutritionTargetsProperties> weekFallback = memoize(() -> personalFallback.forUser(userId));
        LocalDate today = LocalDate.now();
        NutritionMode nutritionMode = nutritionModes.modeOf(userId);
        List<FuelDayRollup> days = start.datesUntil(start.plusDays(7))
            .map(d -> {
                RecoveryPeriodEntity found = weekPeriods.get(d);
                // An OPEN period reaches into the future only as a projection: a day after today is
                // not (yet) a kímélő day, so the week never paints it as one.
                RecoveryPeriodEntity period = found != null && found.getEndedOn() == null && d.isAfter(today)
                    ? null : found;
                RecoveryFuelMode mode = modeOf(period);
                DailyTargets t = project(goal, d, () -> weekMovement.get()
                    .getOrDefault(d, WorkoutWindowQueryService.DayMovement.NONE),
                    mode == RecoveryFuelMode.MAINTENANCE, weekFallback, nutritionMode);
                return FuelDayRollup.builder()
                    .date(d)
                    .targets(targetSet(t, waterMl))
                    .energy(energy(t))
                    .consumed(consumedFor(userId, d))
                    .fuelMode(mode == null ? null : FuelDayRollup.FuelModeEnum.fromValue(mode.name()))
                    .recoveryCategory(period == null ? null
                        : FuelDayRollup.RecoveryCategoryEnum.fromValue(period.getCategory().name()))
                    .recoveryDay(recoveryDay(period, d))
                    .skippedKcal(skippedKcal(mode, stillSkipped(userId, d, weekSkips.getOrDefault(d, List.of())), t))
                    .build();
            })
            .toList();
        return FuelWeekResponse.builder()
            .start(start)
            .days(days)
            .mealScoreAvg(mealScoreAvg(userId, start, end))
            .weightAvgKg(weightAvgKg(userId, start, end))
            .build();
    }

    /**
     * Weekly "AI-atlag": the mean of the week's SCORED meals' deterministic scores (0..1), 3
     * decimals. Unscored (pre-mezo-yta) rows are excluded by the query — a week whose meals are all
     * unscored averages nothing and returns {@code null}.
     */
    private BigDecimal mealScoreAvg(UUID userId, LocalDate start, LocalDate end) {
        return mean(mealRepository.findScoresBetween(userId, start, end), 3);
    }

    /**
     * Weekly weight average (kg, 2 decimals). Folded to ONE value per day first — the day's latest
     * weigh-in, matching the day-level {@code findFirstBy...OrderByCreatedAtDesc} semantics — so a
     * day weighed three times does not out-vote the other six. {@code null} when the week holds no
     * weigh-in.
     */
    private BigDecimal weightAvgKg(UUID userId, LocalDate start, LocalDate end) {
        Map<LocalDate, BigDecimal> latestPerDay = new LinkedHashMap<>();
        for (WeightLogEntity w : weightLogRepository
                .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscCreatedAtAsc(userId, start, end)) {
            latestPerDay.put(w.getDate(), w.getWeightKg()); // ordered asc ⇒ last write per date wins
        }
        return mean(List.copyOf(latestPerDay.values()), 2);
    }

    /** Arithmetic mean, HALF_UP to {@code scale}; {@code null} for an empty sample (honest state). */
    private BigDecimal mean(List<BigDecimal> values, int scale) {
        if (values.isEmpty()) {
            return null;
        }
        BigDecimal sum = BigDecimal.ZERO;
        for (BigDecimal v : values) {
            sum = sum.add(v);
        }
        return sum.divide(BigDecimal.valueOf(values.size()), scale, RoundingMode.HALF_UP);
    }

    private MacroSet consumedFor(UUID userId, LocalDate date) {
        List<MealResponse> meals = mealRepository
            .findByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(userId, date).stream()
            .map(mapper::toResponse)
            .toList();
        return consumed(meals, waterLogService.sumForDay(userId, date));
    }

    private GoalEntity activeGoal(UUID userId) {
        return goalRepository.findByCreatedByAndStatusAndDeletedFalse(userId, "active")
            .stream().findFirst().orElse(null);
    }

    /**
     * The active goal's recept segment covering {@code date}'s goal-week (week derived from
     * startDate — the ContextSnapshotAssembler#goalBlock idiom); {@code null} when there is no
     * goal, no evaluated prescription, or no covering segment (e.g. a date before the goal
     * started). Resolved only inside {@link #project}, which feeds both the FuelDay MacroHero
     * ({@link #getDay} / {@link #getWeek}) and {@link #dailyTargets} (the meal scorer, mezo-3g5w)
     * — one resolution, one projection, so the surfaces can never judge a day against different
     * numbers.
     */
    private GoalPrescriptionJson.Segment segmentFor(GoalEntity goal, LocalDate date) {
        if (goal == null || goal.getStartDate() == null) {
            return null;
        }
        long week = ChronoUnit.DAYS.between(goal.getStartDate(), date) / 7 + 1;
        return GoalPrescriptionJson.currentSegment(goal.getPrescription(), week);
    }

    /**
     * The wire macro set of a projected day ({@link #project}): kcal + protein + carbs + fat from
     * {@link #segmentFor} with per-field config fallback, the day-type pick, the unplanned extra
     * and the BMR floor already applied. {@code waterMl} is caller-resolved (once per request, via
     * {@link DietPreferencesResolver}) since water is never goal-prescribed.
     */
    private static MacroSet targetSet(DailyTargets t, int waterMl) {
        return MacroSet.builder()
            .kcal(BigDecimal.valueOf(t.kcal()))
            .p(BigDecimal.valueOf(t.p()))
            .c(BigDecimal.valueOf(t.c()))
            .f(BigDecimal.valueOf(t.f()))
            .water(BigDecimal.valueOf(waterMl))
            .build();
    }

    /** The served equation on the wire; {@code null} on the static path (no goal snapshot). */
    private static FuelDayEnergy energy(DailyTargets t) {
        DailyTargets.Energy e = t.energy();
        if (e == null) {
            return null;
        }
        return FuelDayEnergy.builder()
            .baseKcal(e.baseKcal())
            .plannedMovementKcal(e.plannedMovementKcal())
            .extraMovementKcal(e.extraMovementKcal())
            .balanceKcal(e.balanceKcal())
            .targetKcal(e.targetKcal())
            .pendingMovementKcal(e.pendingMovementKcal())
            .baseSource(FuelDayEnergy.BaseSourceEnum.fromValue(e.baseSource()))
            .formulaBaseKcal(e.formulaBaseKcal())
            .baseSdKcal(e.baseSdKcal())
            .baseConfidence(e.baseConfidence() == null ? null
                : FuelDayEnergy.BaseConfidenceEnum.fromValue(e.baseConfidence().toLowerCase(Locale.ROOT)))
            .build();
    }

    /**
     * The shared segment → served-targets projection ({@link DayTargetProjector}, mezo-u2pd) with
     * this service's config fallback, the goal snapshot's {@link EnergyBase} (BMR floor + Alap) and
     * the {@link WorkoutWindowQueryService#movementOn} probe bound in: the date's logged planned +
     * extra kcal is credited on top of the base, and a planned session not yet done credits nothing
     * until it is logged (mezo-tb3s2). The probe is lazy — a DB round-trip the config path (no
     * covering segment) must not pay.
     */
    private DailyTargets project(GoalEntity goal, UUID userId, LocalDate date) {
        return project(goal, date, () -> workoutWindowQueryService.movementOn(userId, date), false,
            () -> personalFallback.forUser(userId), nutritionModes.modeOf(userId));
    }

    /**
     * {@code fallback} is the user's own no-goal targets ({@link PersonalNutritionFallback}), read only
     * when no goal segment covers the date; a covering segment keeps the static config for any field
     * it does not carry (legacy segments), exactly as before.
     */
    private DailyTargets project(GoalEntity goal, LocalDate date,
        Supplier<WorkoutWindowQueryService.DayMovement> movement, boolean dropDeficit,
        Supplier<NutritionTargetsProperties> fallback, NutritionMode nutritionMode) {
        GoalPrescriptionJson.Segment seg = segmentFor(goal, date);
        return DayTargetProjector.project(
            seg,
            EnergyBase.of(goal == null ? null : goal.getTdeeBootstrap()),
            movement,
            seg == null ? fallback.get() : targets,
            dropDeficit, nutritionMode);
    }

    private static RecoveryFuelMode modeOf(RecoveryPeriodEntity period) {
        return period == null ? null : RecoveryFuelMode.of(period.getCategory());
    }

    /** 1-based day of the recovery period; null outside one. */
    private static Integer recoveryDay(RecoveryPeriodEntity period, LocalDate date) {
        return period == null ? null : (int) ChronoUnit.DAYS.between(period.getStartDate(), date) + 1;
    }

    /**
     * The skips that still stand: a main meal logged into the skipped slot beats the skip (the day plan's rule), so its
     * share must not leave the budget a second time. {@code <slot>#<n>} is taken by the n-th logged meal of that slot.
     * Snacks are left as skipped: only the day plan's windows can tell which of several snacks was eaten.
     */
    private List<PlannedSkipPolicy.Row> stillSkipped(UUID userId, LocalDate date, List<PlannedSkipPolicy.Row> skips) {
        if (skips.isEmpty()) {
            return skips;
        }
        Map<String, Long> logged = mealRepository
            .findByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(userId, date).stream()
            .collect(Collectors.groupingBy(MealEntity::getSlot, Collectors.counting()));
        return skips.stream()
            .filter(r -> {
                String[] key = r.sessionKey().split("#");
                return "snack".equals(key[0]) || logged.getOrDefault(key[0], 0L) < Integer.parseInt(key[1]);
            })
            .toList();
    }

    /**
     * Σ planned kcal of the day's skipped meal slots, clamped to the served target — 0 in GUIDANCE
     * (no kcal judgement there). A null snapshot counts 0.
     */
    private static int skippedKcal(RecoveryFuelMode mode, List<PlannedSkipPolicy.Row> skips, DailyTargets t) {
        if (mode == RecoveryFuelMode.GUIDANCE) {
            return 0;
        }
        int sum = skips.stream().mapToInt(r -> r.plannedKcal() == null ? 0 : r.plannedKcal()).sum();
        return Math.min(sum, t.kcal());
    }

    /** A supplier that runs {@code source} at most once, on first use. */
    private static <T> Supplier<T> memoize(Supplier<T> source) {
        return new Supplier<>() {
            private T value;
            private boolean done;

            @Override
            public T get() {
                if (!done) {
                    value = source.get();
                    done = true;
                }
                return value;
            }
        };
    }

    /** Kihagyás S3: true on a kímélő-mód day whose kcal target is not judged (GUIDANCE / ESTIMATE). */
    @Transactional(readOnly = true)
    public boolean isUnjudgedDay(UUID userId, LocalDate date) {
        return recoveryMode(userId, date).filter(RecoveryFuelMode::unjudged).isPresent();
    }

    /** Kihagyás S3: how Fuel behaves on a kímélő-mód day; empty on any other. */
    @Transactional(readOnly = true)
    public Optional<RecoveryFuelMode> recoveryMode(UUID userId, LocalDate date) {
        return Optional.ofNullable(modeOf(recoveryPeriods.fuelDays(userId, date, date).get(date)));
    }

    /**
     * The day's resolved macro targets for the meal scorer (mezo-3g5w): the active goal's covering
     * segment via {@link #segmentFor}, per-field config fallback, with the SAME day-type pick
     * ({@link #project}) the hero applies — so the score and the hero can never judge against
     * different numbers. An unplanned-movement day therefore raises the scorer's (and MealCoach's)
     * target too (mezo-32m82). On a MAINTENANCE (injury) kímélő-mód day the deficit is dropped,
     * exactly as {@link #getDay} serves it (Kihagyás S3) — one place decides, so the scorer and the
     * coach never judge against the deficit target the hero no longer shows.
     */
    @Transactional(readOnly = true)
    public DailyTargets dailyTargets(UUID userId, LocalDate date) {
        RecoveryFuelMode mode = modeOf(recoveryPeriods.fuelDays(userId, date, date).get(date));
        return project(activeGoal(userId), date,
            () -> workoutWindowQueryService.movementOn(userId, date), mode == RecoveryFuelMode.MAINTENANCE,
            () -> personalFallback.forUser(userId), nutritionModes.modeOf(userId));
    }

    /**
     * The date's targets with its still-unlogged plan counted in (mezo-r36n9.146, owner decision 2026-12-01) — what
     * the weekly menu and its shopping list are planned for. Same segment, projector and kímélő rule as
     * {@link #dailyTargets}; never a served target, and equal to it once the whole plan is logged.
     */
    @Transactional(readOnly = true)
    public DailyTargets plannedTargets(UUID userId, LocalDate date) {
        RecoveryFuelMode mode = modeOf(recoveryPeriods.fuelDays(userId, date, date).get(date));
        return project(activeGoal(userId), date,
            () -> workoutWindowQueryService.movementOn(userId, date).asPlanned(),
            mode == RecoveryFuelMode.MAINTENANCE, () -> personalFallback.forUser(userId), nutritionModes.modeOf(userId));
    }

    /**
     * A nap állapota EGY adott étkezés ELŐTT (mezo-jcpt.19) — a meal-score context dimenziójának
     * napi bemenete, a {@link #dailyTargets} párja: a hívó old fel, a scorer pure marad.
     *
     * <p>A nap logolt étkezései közül a {@code loggedAt}-nál KORÁBBIAK Σ kcal/fehérjéje, a saját
     * sor id alapján kizárva — az {@code applyScore} update-kor és re-score-kor is fut, amikor az
     * étkezés MÁR benne van a napban, és azonos {@code loggedAt} esetén az id-kizárás az egyetlen
     * biztos szűrő.
     *
     * <p>A tétel-hozzájárulás a KANONIKUS képlettel megy ({@link MealMapper#contribution}:
     * {@code factor = amount / snapshotPer}), nem a nyers snapshot-összeggel — különben egy
     * per-100 g kamra-sorból logolt 250 g a 100 g-os értékkel számolna.
     *
     * <p>A napi sorokat a {@code findWithItems...} fetch-join-os finderrel olvassa (NEM a
     * {@link #getDay} / coach {@code loadDay} által is használt sima finderrel) — így ez a
     * hot write-path hívás (minden {@code applyScore} create/update/rescore-kor lefut) EGY
     * lekérdezésből kapja a napot ÉS a tételeket, nem egy N+1 lazy-load sorozatból.
     *
     * <p>Ismert, gyakorlatban elérhetetlen szélső eset: a {@code !isBefore(loggedAt)} feltétel miatt
     * két AZONOS {@code loggedAt} pillanatú étkezés kölcsönösen kizárja egymást, tehát mindkettő
     * ugyanazt a {@code kcalBefore}-t látja. {@code MealCoachService}'s blokk-összeállítása ezzel
     * szemben lista-sorrendben fut kumulatív összeggel, tehát ott a második a listában MÁR látja az
     * elsőt — ugyanarra a napra a score és a coach-próza így (mikroszekundumos pontosságú egyezés
     * esetén) eltérő napi állapotot mondana. Nincs viselkedésbeli javítás tervezve.
     */
    @Transactional(readOnly = true)
    public DayContext dayContext(UUID userId, LocalDate date, Instant loggedAt, UUID excludeMealId) {
        BigDecimal kcal = BigDecimal.ZERO;
        BigDecimal p = BigDecimal.ZERO;
        for (MealEntity meal : mealRepository
                .findWithItemsByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(userId, date)) {
            if (meal.getId() != null && meal.getId().equals(excludeMealId)) {
                continue;
            }
            if (meal.getLoggedAt() == null || !meal.getLoggedAt().isBefore(loggedAt)) {
                continue;
            }
            for (MealItemEntity item : meal.getItems()) {
                Macros contribution = mapper.contribution(item);
                kcal = kcal.add(contribution.getKcal());
                p = p.add(contribution.getP());
            }
        }
        return DayContext.of(kcal, p);
    }

    /** consumed = Σ meal macros; water = Σ the day's water-log entries. */
    private MacroSet consumed(List<MealResponse> meals, int water) {
        BigDecimal kcal = BigDecimal.ZERO, p = BigDecimal.ZERO, c = BigDecimal.ZERO, f = BigDecimal.ZERO;
        for (MealResponse m : meals) {
            kcal = kcal.add(m.getMacros().getKcal());
            p = p.add(m.getMacros().getP());
            c = c.add(m.getMacros().getC());
            f = f.add(m.getMacros().getF());
        }
        return MacroSet.builder()
            .kcal(kcal).p(p).c(c).f(f)
            .water(BigDecimal.valueOf(water))
            .build();
    }
}
