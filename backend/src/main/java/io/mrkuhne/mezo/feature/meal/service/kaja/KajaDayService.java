package io.mrkuhne.mezo.feature.meal.service.kaja;

import io.mrkuhne.mezo.api.dto.KajaContributor;
import io.mrkuhne.mezo.api.dto.KajaDay;
import io.mrkuhne.mezo.api.dto.KajaEnergy;
import io.mrkuhne.mezo.api.dto.KajaGlucose;
import io.mrkuhne.mezo.api.dto.KajaGoalItem;
import io.mrkuhne.mezo.api.dto.KajaMacros;
import io.mrkuhne.mezo.api.dto.KajaMeal;
import io.mrkuhne.mezo.api.dto.KajaQuality;
import io.mrkuhne.mezo.api.dto.KajaWeekDay;
import io.mrkuhne.mezo.feature.biometrics.checkin.config.OwnerZoneProperties;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.daymarker.entity.DayMarkerEntity;
import io.mrkuhne.mezo.feature.daymarker.repository.DayMarkerRepository;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemEntity;
import io.mrkuhne.mezo.feature.meal.repository.KajaGoalOverrideRepository;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.meal.service.MealService;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import io.mrkuhne.mezo.feature.meal.service.dayplan.DayPlanService;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayInput.Line;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayInput.Meal;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayInput.Window;
import io.mrkuhne.mezo.feature.nutrition.service.MealScoringService.ScoredLine;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.feature.wearable.entity.DailyMetricEntity;
import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.feature.wearable.repository.DailyMetricRepository;
import io.mrkuhne.mezo.feature.wearable.repository.WearableWorkoutRepository;
import io.mrkuhne.mezo.feature.wearable.service.BurnedEnergy;
import io.mrkuhne.mezo.feature.wearable.service.WorkoutOverlap;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Clock;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The Kaja page's day aggregate (mezo-r36n9.288.8, spec §7): one read assembles the meals, their scoring lines, the
 * goals, water, workouts, sleep, the alcohol marker and active energy, runs {@link KajaContributorEngine} and maps
 * the result — plus the week strip from the same engine. Nothing here invents a number: missing data stays null.
 */
@Service
@RequiredArgsConstructor
public class KajaDayService {

    private static final Pattern DOSE = Pattern.compile("(\\d+(?:[.,]\\d+)?)\\s*(mg|g)?", Pattern.CASE_INSENSITIVE);
    private static final double ASSUMED_SUGAR_SHARE = 0.3;
    private static final int REGULARITY_HALF_WINDOW_MIN = 90;

    private final MealRepository meals;
    private final MealService mealService;
    private final KajaGoalService goalService;
    private final KajaContributorEngine engine;
    private final KajaGoalOverrideRepository goalRepository;
    private final WaterLogService waterLogService;
    private final WorkoutWindowQueryService workoutWindows;
    private final SleepLogRepository sleepLogs;
    private final DayMarkerRepository dayMarkers;
    private final DailyMetricRepository dailyMetrics;
    private final WearableWorkoutRepository wearableWorkouts;
    private final DayPlanService dayPlanService;
    private final OwnerZoneProperties ownerZone;
    private final ObjectProvider<Clock> clock;
    private final FoodComposition composition;

    @Transactional(readOnly = true)
    public KajaDay day(UUID owner, LocalDate date) {
        return day(owner, date, true);
    }

    /** {@code withWeek = false} leaves the week strip empty — the score-only reads of Ma and Napló skip six days. */
    @Transactional(readOnly = true)
    public KajaDay day(UUID owner, LocalDate date, boolean withWeek) {
        Map<LocalDate, Boolean> omega3Memo = new HashMap<>();
        Assembled a = assemble(owner, date, true, omega3Memo);
        KajaResult r = a.result;
        Integer active = activeKcal(owner, date);
        int eaten = (int) Math.round(a.eatenKcal);

        return KajaDay.builder()
            .date(date)
            .locked(r.locked())
            .kcalToUnlock(r.kcalToUnlock())
            .score(r.score())
            .quality(r.quality() == null ? null : KajaQuality.builder()
                .word(qualityWord(r.quality())).fraction(round2(r.quality())).build())
            .glucose(r.locked() || a.mealEntities.isEmpty() ? null : glucose(r))
            .energy(KajaEnergy.builder().eatenKcal(eaten).activeKcal(active)
                .netKcal(active == null ? null : eaten - active).build())
            .macros(macros(a))
            .goals(goalItems(a))
            .contributors(r.contributors().stream().map(KajaDayService::contributor).toList())
            .meals(a.mealEntities.stream().map(m -> meal(m, a, r)).toList())
            .week(withWeek ? week(owner, date, a, omega3Memo) : List.of())
            .build();
    }

    @Transactional
    public KajaGoalItem setGoal(UUID owner, String key, BigDecimal value, LocalDate date) {
        LocalDate day = date != null ? date : today();
        KajaGoal g = goalService.override(owner, key, value, day);
        return goalItem(g, null);
    }

    private List<KajaWeekDay> week(UUID owner, LocalDate date, Assembled current, Map<LocalDate, Boolean> omega3Memo) {
        LocalDate monday = date.with(DayOfWeek.MONDAY);
        LocalDate today = today();
        List<KajaWeekDay> out = new ArrayList<>(7);
        for (int i = 0; i < 7; i++) {
            LocalDate d = monday.plusDays(i);
            if (d.isAfter(today)) {
                out.add(KajaWeekDay.builder().date(d).locked(false).build());
                continue;
            }
            // full: the ring must be the day's own score, history-based contributors included (final review I-1)
            Assembled a = d.equals(date) ? current : assemble(owner, d, true, omega3Memo);
            out.add(KajaWeekDay.builder().date(d).score(a.result.score())
                .locked(a.result.locked() && !a.mealEntities.isEmpty()).build());
        }
        return out;
    }

    /** Everything the engine needs for one day; {@code full} adds the history-based inputs (sleep, regularity). */
    private Assembled assemble(UUID owner, LocalDate date, boolean full, Map<LocalDate, Boolean> omega3Memo) {
        ZoneId zone = ownerZone.zoneId();
        List<MealEntity> dayMeals = meals.findWithItemsByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(owner, date);
        List<KajaGoal> goals = goalService.goals(owner, date);
        Map<String, Double> targets = new HashMap<>();
        goals.forEach(g -> targets.put(g.key(), g.target().doubleValue()));

        List<Line> lines = new ArrayList<>();
        List<Meal> engineMeals = new ArrayList<>();
        for (MealEntity m : dayMeals) {
            double kcal = 0, p = 0, c = 0, f = 0, sugar = 0, fiber = 0;
            for (ScoredLine l : mealService.scoringLinesOf(owner, m)) {
                Line line = toLine(m.getId(), l);
                lines.add(line);
                kcal += line.kcal();
                p += line.p();
                c += line.c();
                f += line.f();
                sugar += line.sugarG() != null ? line.sugarG() : line.c() * ASSUMED_SUGAR_SHARE;
                fiber += line.fiberG() != null ? line.fiberG() : 0;
            }
            LocalTime at = m.getLoggedAt() == null ? LocalTime.NOON : m.getLoggedAt().atZone(zone).toLocalTime();
            engineMeals.add(new Meal(m.getId(), at, kcal, p, c, f, sugar, fiber));
        }

        int water = waterLogService.sumForDay(owner, date);
        List<LocalTime> workoutEnds = workoutWindows.windowsFor(owner, date).stream()
            .filter(w -> w.end() != null && w.done()).map(WorkoutWindowQueryService.Window::end).toList();
        LocalTime bedtime = full ? medianBedtime(owner, date) : null;
        int loggedDays = full ? loggedDays(owner, date) : 0;
        List<Window> windows = full && loggedDays >= 7 ? planWindows(owner, date) : List.of();
        LocalDate today = today();
        LocalTime now = date.equals(today) ? LocalTime.now(clock.getIfAvailable(Clock::systemUTC).withZone(zone)) : null;
        Boolean alcohol = dayMarkers.findByCreatedByAndMarkerDateAndKindAndDeletedFalse(owner, date, "ALCOHOL")
            .map(DayMarkerEntity::getCount).map(cnt -> cnt > 0).orElse(null);

        omega3Memo.put(date, dayHasOmega3(lines));
        Integer omega3Days = full ? omega3Days(owner, date, omega3Memo) : null;
        KajaDayInput in = new KajaDayInput(lines, engineMeals, targets, water > 0 ? water : null, workoutEnds, bedtime,
            loggedDays, windows, now, alcohol, null, omega3Days);
        Assembled a = new Assembled();
        a.mealEntities = dayMeals;
        a.lines = lines;
        a.engineMeals = engineMeals;
        a.goals = goals;
        a.water = water > 0 ? water : null;
        a.eatenKcal = lines.stream().mapToDouble(Line::kcal).sum();
        a.result = engine.score(in);
        a.creatineG = full ? creatineG(owner, date) : null;
        return a;
    }

    /**
     * A scoring line with its step-2 extras: grams, the composition table's micros for those grams and the food's tags
     * (both null when the name matches no food or the unit is not a mass).
     */
    private Line toLine(UUID mealId, ScoredLine l) {
        Double grams = n(l.amountG());
        Optional<FoodComposition.Food> food = composition.match(l.name());
        Map<String, Double> micros = null;
        if (food.isPresent() && grams != null) {
            Map<String, Double> m = new HashMap<>();
            food.get().per100().forEach((k, v) -> m.put(k, v * grams / 100.0));
            micros = m;
        }
        // tags only from a matched food with grams: a pantry category alone is no knowledge of them (review I-1)
        Set<String> tags = micros != null ? food.get().tags() : null;
        String category = l.category() != null ? l.category()
            : food.flatMap(f -> f.tags().stream().map(TAG_CATEGORY::get).filter(Objects::nonNull).findFirst()).orElse(null);
        return new Line(mealId, d(l.kcal()), d(l.p()), d(l.c()), d(l.f()), n(l.fiberG()), n(l.sugarG()), n(l.saltG()),
            n(l.saturatedFatG()), l.nova(), category, grams, micros, tags);
    }

    private static Boolean dayHasOmega3(List<Line> lines) {
        if (lines.stream().noneMatch(l -> l.tags() != null)) {
            return null;
        }
        return lines.stream().anyMatch(l -> l.tags() != null && l.tags().contains("omega3"));
    }

    /** Days of the last three (today included) with an omega-3 food; null when none of them has tagged lines. */
    private Integer omega3Days(UUID owner, LocalDate date, Map<LocalDate, Boolean> memo) {
        int hits = 0;
        boolean anyKnown = false;
        for (int i = 0; i < 3; i++) {
            LocalDate d = date.minusDays(i);
            if (!memo.containsKey(d)) { // the memo keeps nulls: "no tagged line that day"
                List<Line> ls = new ArrayList<>();
                for (MealEntity m : meals.findWithItemsByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(owner, d)) {
                    mealService.scoringLinesOf(owner, m).forEach(l -> ls.add(toLine(m.getId(), l)));
                }
                memo.put(d, dayHasOmega3(ls));
            }
            Boolean has = memo.get(d);
            if (has != null) {
                anyKnown = true;
                hits += has ? 1 : 0;
            }
        }
        return anyKnown ? hits : null;
    }

    private LocalTime medianBedtime(UUID owner, LocalDate date) {
        List<Integer> mins = new ArrayList<>();
        for (SleepLogEntity s : sleepLogs.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner,
            date.minusDays(14), date)) {
            if (s.getBedtime() == null) {
                continue;
            }
            try {
                LocalTime t = LocalTime.parse(s.getBedtime().length() == 4 ? "0" + s.getBedtime() : s.getBedtime());
                int m = t.getHour() * 60 + t.getMinute();
                mins.add(m < 12 * 60 ? m + 1440 : m); // after-midnight bedtimes belong to the same evening
            } catch (java.time.format.DateTimeParseException ignored) {
                // an unreadable bedtime is skipped, never guessed
            }
        }
        if (mins.size() < 5) {
            return null;
        }
        mins.sort(Integer::compare);
        int median = mins.get(mins.size() / 2) % 1440;
        return LocalTime.of(median / 60, median % 60);
    }

    private int loggedDays(UUID owner, LocalDate date) {
        return (int) meals.findByCreatedByAndDeletedFalseAndMealDateBetweenOrderByMealDateAsc(owner, date.minusDays(13),
            date).stream().map(MealEntity::getMealDate).distinct().count();
    }

    private List<Window> planWindows(UUID owner, LocalDate date) {
        return dayPlanService.skeleton(owner, date).windows().stream().map(w -> {
            int from = Math.max(0, w.atMin() - REGULARITY_HALF_WINDOW_MIN);
            int to = Math.min(1439, w.atMin() + REGULARITY_HALF_WINDOW_MIN);
            return new Window(LocalTime.of(from / 60, from % 60), LocalTime.of(to / 60, to % 60));
        }).toList();
    }

    private Integer activeKcal(UUID owner, LocalDate date) {
        Integer day = dailyMetrics.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(owner, date, date).stream()
            .map(DailyMetricEntity::getActiveKcal).filter(Objects::nonNull).findFirst().orElse(null);
        return BurnedEnergy.of(day, WorkoutOverlap.distinct(wearableWorkouts
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(owner, date, date)).stream()
            .map(WearableWorkoutEntity::getKcal).toList());
    }

    /** Σ grams of the day's creatine intakes; a dose text without a number is skipped. */
    private Double creatineG(UUID owner, LocalDate date) {
        double sum = 0;
        for (String dose : goalRepository.creatineDoses(owner, date)) {
            if (dose == null) {
                continue;
            }
            Matcher m = DOSE.matcher(dose);
            if (m.find()) {
                double v = Double.parseDouble(m.group(1).replace(',', '.'));
                sum += "mg".equalsIgnoreCase(m.group(2)) ? v / 1000 : v;
            }
        }
        return sum;
    }

    private KajaMacros macros(Assembled a) {
        Function<String, Integer> target = k -> a.goals.stream().filter(g -> g.key().equals(k)).findFirst()
            .map(g -> g.target().intValue()).orElse(0);
        return KajaMacros.builder()
            .p((int) Math.round(a.lines.stream().mapToDouble(Line::p).sum()))
            .c((int) Math.round(a.lines.stream().mapToDouble(Line::c).sum()))
            .f((int) Math.round(a.lines.stream().mapToDouble(Line::f).sum()))
            .targetP(target.apply("protein")).targetC(target.apply("carbs")).targetF(target.apply("fat"))
            .build();
    }

    private List<KajaGoalItem> goalItems(Assembled a) {
        return a.goals.stream().map(g -> goalItem(g, value(g.key(), a))).toList();
    }

    /** Today's amount of a goal: what was logged; null when no line knows the fact (never zero for "unknown"). */
    private static BigDecimal value(String key, Assembled a) {
        Double v = switch (key) {
            case "kcal" -> a.eatenKcal;
            case "protein" -> a.lines.stream().mapToDouble(Line::p).sum();
            case "carbs" -> a.lines.stream().mapToDouble(Line::c).sum();
            case "fat" -> a.lines.stream().mapToDouble(Line::f).sum();
            case "fiber" -> known(a.lines, Line::fiberG);
            case "sugar" -> known(a.lines, Line::sugarG);
            case "salt" -> known(a.lines, Line::saltG);
            case "satfat" -> known(a.lines, Line::satfatG);
            case "water" -> a.water == null ? null : a.water.doubleValue();
            case "creatine" -> a.creatineG;
            default -> FoodComposition.MICRO_KEYS.contains(key) ? coveredMicro(a, key) : null;
        };
        if (v == null) {
            return null;
        }
        int scale = "salt".equals(key) || "creatine".equals(key) || "iron".equals(key) || "zinc".equals(key)
            || "vitd".equals(key) || "b12".equals(key) ? 1 : 0;
        return BigDecimal.valueOf(v).setScale(scale, RoundingMode.HALF_UP);
    }

    /** A micro's day amount scaled up from the lines that know it; null below half the day's kcal (step 2). */
    private static Double coveredMicro(Assembled a, String key) {
        if (a.eatenKcal <= 0) {
            return null;
        }
        double covered = 0, sum = 0;
        for (Line l : a.lines) {
            Double v = l.micros() == null ? null : l.micros().get(key);
            if (v != null) {
                covered += l.kcal();
                sum += v;
            }
        }
        double coverage = covered / a.eatenKcal;
        return coverage < 0.5 ? null : sum / coverage;
    }

    private static Double known(List<Line> lines, Function<Line, Double> fact) {
        List<Double> vs = lines.stream().map(fact).filter(Objects::nonNull).toList();
        return vs.isEmpty() ? null : vs.stream().mapToDouble(Double::doubleValue).sum();
    }

    private static KajaGoalItem goalItem(KajaGoal g, BigDecimal value) {
        return KajaGoalItem.builder()
            .key(g.key())
            .group(KajaGoalItem.GroupEnum.fromValue(g.group().name()))
            .unit(g.unit())
            .value(value)
            .target(g.target())
            .autoTarget(g.autoTarget())
            .own(g.own())
            .build();
    }

    private static KajaContributor contributor(KajaResult.Contributor c) {
        return KajaContributor.builder()
            .key(c.key()).sign(c.sign())
            .points(BigDecimal.valueOf(c.points()).setScale(1, RoundingMode.HALF_UP))
            .max(BigDecimal.valueOf(c.max()).setScale(1, RoundingMode.HALF_UP))
            .valueText(c.valueText())
            .mealIds(c.mealIds())
            .build();
    }

    private KajaMeal meal(MealEntity m, Assembled a, KajaResult r) {
        Meal em = a.engineMeals.stream().filter(x -> x.id().equals(m.getId())).findFirst().orElseThrow();
        String band = r.glucoseBands().get(m.getId());
        return KajaMeal.builder()
            .id(m.getId())
            .at(m.getLoggedAt() == null ? null : m.getLoggedAt().atZone(ownerZone.zoneId()).toOffsetDateTime())
            .name(name(m))
            .slot(m.getSlot())
            .kcal((int) Math.round(em.kcal())).p((int) Math.round(em.p())).c((int) Math.round(em.c()))
            .f((int) Math.round(em.f()))
            .score(m.getScore() == null ? null : m.getScore().setScale(0, RoundingMode.HALF_UP).intValue())
            .glucoseBand(band == null || em.c() <= 0 ? null : KajaMeal.GlucoseBandEnum.fromValue(band))
            .hasPhoto(m.getPhotoId() != null)
            .build();
    }

    private static String name(MealEntity m) {
        if (m.getTitle() != null && !m.getTitle().isBlank()) {
            return m.getTitle();
        }
        return m.getItems().stream().map(MealItemEntity::getSnapshotName).filter(Objects::nonNull).findFirst()
            .orElse("Étkezés");
    }

    private static KajaGlucose glucose(KajaResult r) {
        int spikes = (int) r.glucoseBands().values().stream().filter("high"::equals).count();
        String word = spikes == 0 ? "nyugodt" : spikes == 1 ? "egy kiugrás" : "több kiugrás";
        return KajaGlucose.builder().word(word).spikes(spikes).build();
    }

    static String qualityWord(double q) {
        return q < 0.4 ? "gyenge" : q < 0.6 ? "közepes" : q < 0.8 ? "jó" : "kiváló";
    }

    private LocalDate today() {
        return LocalDate.now(clock.getIfAvailable(Clock::systemUTC).withZone(ownerZone.zoneId()));
    }

    private static BigDecimal round2(double v) {
        return BigDecimal.valueOf(v).setScale(2, RoundingMode.HALF_UP);
    }

    private static final Map<String, String> TAG_CATEGORY = Map.of("veg", "vegetables", "fruit", "fruits",
        "legume", "legumes", "wholegrain", "grains");

    private static double d(BigDecimal v) {
        return v == null ? 0 : v.doubleValue();
    }

    private static Double n(BigDecimal v) {
        return v == null ? null : v.doubleValue();
    }

    private static final class Assembled {
        List<MealEntity> mealEntities;
        List<Line> lines;
        List<Meal> engineMeals;
        List<KajaGoal> goals;
        Integer water;
        Double creatineG;
        double eatenKcal;
        KajaResult result;
    }
}
