package io.mrkuhne.mezo.feature.lifegoal.service;

import io.mrkuhne.mezo.api.dto.GoalDayEntry;
import io.mrkuhne.mezo.api.dto.LifeGoalDimension;
import io.mrkuhne.mezo.api.dto.LifeGoalProgressResponse;
import io.mrkuhne.mezo.api.dto.LifeGoalTodayResponse;
import io.mrkuhne.mezo.api.dto.LifeGoalTodaySummary;
import io.mrkuhne.mezo.api.dto.PillarDayEntry;
import io.mrkuhne.mezo.api.dto.PillarDayStatus;
import io.mrkuhne.mezo.api.dto.PillarProgress;
import io.mrkuhne.mezo.api.dto.TrendArrow;
import io.mrkuhne.mezo.feature.lifegoal.catalog.SignalCatalog;
import io.mrkuhne.mezo.feature.lifegoal.catalog.SignalCatalogEntry;
import io.mrkuhne.mezo.feature.lifegoal.engine.LifeGoalScorer;
import io.mrkuhne.mezo.feature.lifegoal.engine.LifeGoalScorer.WeightedStatus;
import io.mrkuhne.mezo.feature.lifegoal.engine.PillarDayScore;
import io.mrkuhne.mezo.feature.lifegoal.engine.SignalSource;
import io.mrkuhne.mezo.feature.lifegoal.engine.SignalWindow;
import io.mrkuhne.mezo.feature.lifegoal.entity.LifeGoalEntity;
import io.mrkuhne.mezo.feature.lifegoal.entity.LifeGoalPillarDayEntity;
import io.mrkuhne.mezo.feature.lifegoal.entity.LifeGoalPillarEntity;
import io.mrkuhne.mezo.feature.lifegoal.repository.LifeGoalPillarDayRepository;
import io.mrkuhne.mezo.feature.lifegoal.repository.LifeGoalPillarRepository;
import io.mrkuhne.mezo.feature.lifegoal.repository.LifeGoalRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.SortedMap;
import java.util.TreeMap;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Progress/evaluate/today assembly (Task 5, mezo-iizd.5, spec §5): stored {@code
 * life_goal_pillar_day} rows win, missing days are computed on read (never written by a plain
 * read). {@code evaluate} is the only writer here — it upserts the last 3 CLOSED days.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.LIFEGOAL_SWITCH, havingValue = "true")
public class LifeGoalProgressService {

    private static final int PROGRESS_WINDOW_DAYS = 28;
    private static final int RECENT_WINDOW_DAYS = 7;
    private static final double DOT_HIT = 0.66;
    private static final double DOT_PARTIAL = 0.33;
    private static final int SCALE = 3;

    private final LifeGoalService lifeGoalService;
    private final LifeGoalRepository goalRepository;
    private final LifeGoalPillarRepository pillarRepository;
    private final LifeGoalPillarDayRepository pillarDayRepository;
    private final List<SignalSource> sources;
    private final SignalCatalog signalCatalog;

    /** Tárolt sorok győznek; hiányzó nap olvasáskor számolódik (NEM íródik). from > to → 400. */
    @Transactional(readOnly = true)
    public LifeGoalProgressResponse progress(UUID userId, UUID goalId, LocalDate from, LocalDate to) {
        LifeGoalEntity goal = lifeGoalService.requireOwned(userId, goalId);
        if (from.isAfter(to)) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("VALIDATION_INVALID_VALUE", "to").build(), HttpStatus.BAD_REQUEST);
        }
        List<LifeGoalPillarEntity> activePillars = activePillars(goalId);
        return buildProgress(userId, goal, activePillars, from, to);
    }

    /** Az utolsó 3 LEZÁRT nap (tegnap, −2, −3) upsertje minden aktív pillérre, majd 28 napos progress. */
    @Transactional
    public LifeGoalProgressResponse evaluate(UUID userId, UUID goalId) {
        LifeGoalEntity goal = lifeGoalService.requireOwned(userId, goalId);
        // Captured once: evaluateDays and the response window must share one clock read, or a
        // midnight crossing mid-call skews the two against each other.
        LocalDate today = LocalDate.now();
        evaluateDays(userId, goal, today);
        return buildProgress(userId, goal, activePillars(goal.getId()),
            today.minusDays(PROGRESS_WINDOW_DAYS - 1), today);
    }

    /**
     * The writer half, response-free (mezo-iizd.6): upserts the last 3 closed days of every active
     * pillar and grants pillar-hit XP. Ownership is the caller's business — the nightly job iterates
     * its own users' goals, the HTTP path goes through {@link #evaluate}. A non-{@code active} goal
     * (draft/parked/done/archived) writes no rows and awards no XP — this is the single status
     * guard both writers share, so the manual {@code POST /{id}/evaluate} path and
     * {@link LifeGoalEvalJob} can never disagree on what "evaluable" means.
     */
    @Transactional
    public void evaluateDays(UUID userId, LifeGoalEntity goal) {
        evaluateDays(userId, goal, LocalDate.now());
    }

    /** Same as {@link #evaluateDays(UUID, LifeGoalEntity)}, with the caller's clock read (mezo-iizd.8). */
    @Transactional
    public void evaluateDays(UUID userId, LifeGoalEntity goal, LocalDate today) {
        if (!LifeGoalEntity.STATUS_ACTIVE.equals(goal.getStatus())) {
            return;
        }
        // Newest-first (yesterday, -2, -3): the three closed days the nightly rewrite window covers.
        List<LocalDate> closedDays = List.of(today.minusDays(1), today.minusDays(2), today.minusDays(3));
        LocalDate latestClosed = today.minusDays(1);
        LocalDate wideFrom = latestClosed.minusDays(PROGRESS_WINDOW_DAYS);
        for (LifeGoalPillarEntity pillar : activePillars(goal.getId())) {
            SignalWindow window = windowFor(userId, pillar, wideFrom, latestClosed);
            for (LocalDate day : closedDays) {
                PillarDayScore score = LifeGoalScorer.scoreDay(pillar.getKind(), pillar.getRule(), day, window);
                upsertPillarDay(pillar, day, score);
            }
        }
    }

    /**
     * A late log of {@code from} (mezo-r36n9.585): what was already scored from that day on is scored again, the later
     * days too, because an average rests on the days before it. A day without a stored score is computed when it is
     * read, so it is left alone; a goal that is not active keeps its history.
     */
    @Transactional
    public void rescore(UUID userId, LocalDate from, LocalDate latestClosed) {
        goalRepository.findByCreatedByAndDeletedFalseOrderByCreatedAtDesc(userId).stream()
            .filter(goal -> LifeGoalEntity.STATUS_ACTIVE.equals(goal.getStatus()))
            .flatMap(goal -> activePillars(goal.getId()).stream())
            .forEach(pillar -> rescore(userId, pillar, from, latestClosed));
    }

    private void rescore(UUID userId, LifeGoalPillarEntity pillar, LocalDate from, LocalDate latestClosed) {
        List<LifeGoalPillarDayEntity> scored = pillarDayRepository
            .findByPillarIdInAndDayBetweenAndDeletedFalseOrderByDayAsc(List.of(pillar.getId()), from, latestClosed);
        if (scored.isEmpty()) {
            return;
        }
        SignalWindow window = windowFor(userId, pillar, from.minusDays(PROGRESS_WINDOW_DAYS), latestClosed);
        scored.forEach(row ->
            save(row, LifeGoalScorer.scoreDay(pillar.getKind(), pillar.getRule(), row.getDay(), window)));
    }

    /** Aktív célonként: nyíl + 7 napi cél-pont-pötty + mai pillér-számláló. */
    @Transactional(readOnly = true)
    public LifeGoalTodayResponse today(UUID userId) {
        return today(userId, LocalDate.now());
    }

    /** Dátum-paraméteres változat (mezo-iizd.10): a companion-snapshot determinizmusa miatt a
     *  hívó mondja meg, mi a „ma" — a HTTP-út a fenti overloadon át változatlan. */
    @Transactional(readOnly = true)
    public LifeGoalTodayResponse today(UUID userId, LocalDate today) {
        return summary(userId, today.minusDays(RECENT_WINDOW_DAYS - 1), today);
    }

    /**
     * A {@link #today} ablakos általánosítása (mezo-a9os): a 7 napos ablakot a HÍVÓ adja meg,
     * nem a mai nap rögzíti.
     *
     * <p>A heti visszatekintés a {@code [D-7, D-1]} hetet nézi, a {@code today()} viszont a
     * {@code [most-6, most]} ablakot — a kettő egy nappal el van tolva, így a reviewed hétfő
     * kiesett, a mai (~7 órás) hétfő pedig bekerült. A blokk ezt eddig CÍMKÉZÉSSEL kezelte
     * („AZ ELMÚLT 7 NAP"); innentől valóban a lezárt hetet méri.
     *
     * <p>A {@code pillarsHitToday} az ablak UTOLSÓ napjára értendő — egy lezárt héten ez a hét
     * utolsó napja, nem a mai. A heti prompt-blokk amúgy sem rendereli.
     *
     * <p>Az ablak KÖTELEZŐEN 7 napos: a válasz {@code days7} mezője hét elemet ígér, és egy
     * más hosszúságú ablak csendben hazudna a fogyasztóinak.
     */
    @Transactional(readOnly = true)
    public LifeGoalTodayResponse summary(UUID userId, LocalDate from, LocalDate to) {
        if (ChronoUnit.DAYS.between(from, to) != RECENT_WINDOW_DAYS - 1) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("VALIDATION_INVALID_VALUE", "to").build(), HttpStatus.BAD_REQUEST);
        }
        List<LifeGoalEntity> activeGoals = goalRepository.findByCreatedByAndDeletedFalseOrderByCreatedAtDesc(userId)
            .stream().filter(g -> LifeGoalEntity.STATUS_ACTIVE.equals(g.getStatus())).toList();
        List<LifeGoalTodaySummary> summaries = activeGoals.stream()
            .map(goal -> buildTodaySummary(userId, goal, from, to)).toList();
        return LifeGoalTodayResponse.builder().goals(summaries).build();
    }

    // ==== progress assembly ====

    private LifeGoalProgressResponse buildProgress(
        UUID userId, LifeGoalEntity goal, List<LifeGoalPillarEntity> activePillars, LocalDate from, LocalDate to
    ) {
        GoalComputation computation = compute(userId, activePillars, from, to);
        String goalArrow = LifeGoalScorer.arrow(computation.goalPoints(), to);
        List<GoalDayEntry> days = new ArrayList<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            Double point = computation.goalPoints().get(day);
            days.add(GoalDayEntry.builder().day(day).point(point == null ? null : BigDecimal.valueOf(point)).build());
        }
        List<PillarProgress> pillars = activePillars.stream()
            .map(p -> buildPillarProgress(p, computation.byPillar().get(p.getId()), from, to))
            .toList();
        List<String> conflicts = findConflicts(userId, goal, activePillars);
        return LifeGoalProgressResponse.builder()
            .goalId(goal.getId()).from(from).to(to)
            .arrow(TrendArrow.fromValue(goalArrow))
            .weeklyPct(weeklyPct(computation.goalPoints(), to))
            .days(days).pillars(pillars).conflicts(conflicts)
            .build();
    }

    private LifeGoalTodaySummary buildTodaySummary(UUID userId, LifeGoalEntity goal,
            LocalDate windowStart, LocalDate windowEnd) {
        LocalDate computeFrom = windowEnd.minusDays(PROGRESS_WINDOW_DAYS - 1);
        List<LifeGoalPillarEntity> activePillars = activePillars(goal.getId());
        GoalComputation computation = compute(userId, activePillars, computeFrom, windowEnd);
        String arrow = LifeGoalScorer.arrow(computation.goalPoints(), windowEnd);
        List<PillarDayStatus> days7 = new ArrayList<>();
        for (LocalDate day = windowStart; !day.isAfter(windowEnd); day = day.plusDays(1)) {
            days7.add(dotStatus(computation.goalPoints().get(day)));
        }
        int pillarsHit = (int) activePillars.stream()
            .filter(p -> {
                PillarDayScore score = computation.byPillar().get(p.getId()).get(windowEnd);
                return score != null && "hit".equals(score.status());
            }).count();
        return LifeGoalTodaySummary.builder()
            .goalId(goal.getId()).title(goal.getTitle())
            .dimension(LifeGoalDimension.fromValue(goal.getDimension()))
            .arrow(TrendArrow.fromValue(arrow))
            .days7(days7)
            .pillarsTotal(activePillars.size())
            .pillarsHitToday(pillarsHit)
            .build();
    }

    private record GoalComputation(Map<UUID, SortedMap<LocalDate, PillarDayScore>> byPillar, Map<LocalDate, Double> goalPoints) {}

    /** Scores every active pillar over {@code [from-28, to]}, stored rows in {@code [from, to]} winning. */
    private GoalComputation compute(UUID userId, List<LifeGoalPillarEntity> activePillars, LocalDate from, LocalDate to) {
        LocalDate wideFrom = from.minusDays(PROGRESS_WINDOW_DAYS);
        Map<UUID, SortedMap<LocalDate, PillarDayScore>> byPillar = new LinkedHashMap<>();
        for (LifeGoalPillarEntity pillar : activePillars) {
            SignalWindow window = windowFor(userId, pillar, wideFrom, to);
            SortedMap<LocalDate, PillarDayScore> perDay = new TreeMap<>();
            for (LocalDate day = wideFrom; !day.isAfter(to); day = day.plusDays(1)) {
                perDay.put(day, LifeGoalScorer.scoreDay(pillar.getKind(), pillar.getRule(), day, window));
            }
            byPillar.put(pillar.getId(), perDay);
        }
        List<UUID> pillarIds = activePillars.stream().map(LifeGoalPillarEntity::getId).toList();
        if (!pillarIds.isEmpty()) {
            for (LifeGoalPillarDayEntity stored
                : pillarDayRepository.findByPillarIdInAndDayBetweenAndDeletedFalseOrderByDayAsc(pillarIds, wideFrom, to)) {
                SortedMap<LocalDate, PillarDayScore> perDay = byPillar.get(stored.getPillarId());
                if (perDay != null) {
                    perDay.put(stored.getDay(),
                        new PillarDayScore(stored.getStatus(), stored.getValue(), stored.getTarget(), stored.getBaseline()));
                }
            }
        }
        Map<LocalDate, Double> goalPoints = new TreeMap<>();
        for (LocalDate day = wideFrom; !day.isAfter(to); day = day.plusDays(1)) {
            List<WeightedStatus> statuses = new ArrayList<>();
            for (LifeGoalPillarEntity pillar : activePillars) {
                PillarDayScore score = byPillar.get(pillar.getId()).get(day);
                if (score != null) {
                    statuses.add(new WeightedStatus(pillar.getWeight(), score.status()));
                }
            }
            Double point = LifeGoalScorer.dailyPoint(statuses);
            if (point != null) {
                goalPoints.put(day, point);
            }
        }
        return new GoalComputation(byPillar, goalPoints);
    }

    private PillarProgress buildPillarProgress(
        LifeGoalPillarEntity pillar, SortedMap<LocalDate, PillarDayScore> perDay, LocalDate from, LocalDate to
    ) {
        List<PillarDayEntry> days = new ArrayList<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            PillarDayScore score = perDay.get(day);
            days.add(PillarDayEntry.builder().day(day)
                .status(PillarDayStatus.fromValue(score.status()))
                .value(score.value()).target(score.target()).baseline(score.baseline())
                .build());
        }
        Map<LocalDate, Double> series = new TreeMap<>();
        perDay.forEach((day, score) -> {
            Double point = pointOf(score.status());
            if (point != null) {
                series.put(day, point);
            }
        });
        String arrow = LifeGoalScorer.arrow(series, to);
        return PillarProgress.builder()
            .pillarId(pillar.getId()).arrow(TrendArrow.fromValue(arrow))
            .currentValue(averageValue(perDay, to))
            .referenceValue(referenceValue(pillar, perDay, to))
            .missingHitDays(missingHitDays(pillar, perDay, to, arrow))
            .days(days)
            .build();
    }

    private static Double pointOf(String status) {
        return LifeGoalScorer.dailyPoint(List.of(new WeightedStatus(1, status)));
    }

    private static BigDecimal averageValue(SortedMap<LocalDate, PillarDayScore> perDay, LocalDate to) {
        List<BigDecimal> values = new ArrayList<>();
        for (int i = 0; i < RECENT_WINDOW_DAYS; i++) {
            PillarDayScore score = perDay.get(to.minusDays(i));
            if (score != null && score.value() != null) {
                values.add(score.value());
            }
        }
        if (values.isEmpty()) {
            return null;
        }
        BigDecimal sum = values.stream().reduce(BigDecimal.ZERO, BigDecimal::add);
        return sum.divide(BigDecimal.valueOf(values.size()), SCALE, RoundingMode.HALF_UP);
    }

    private static BigDecimal referenceValue(
        LifeGoalPillarEntity pillar, SortedMap<LocalDate, PillarDayScore> perDay, LocalDate to
    ) {
        PillarDayScore todayScore = perDay.get(to);
        return switch (pillar.getKind()) {
            case "habit", "average" -> pillar.getRule().threshold();
            case "target", "linked" -> todayScore == null ? null : todayScore.target();
            case "baseline" -> todayScore == null ? null : todayScore.baseline();
            default -> null;
        };
    }

    private static Integer missingHitDays(
        LifeGoalPillarEntity pillar, SortedMap<LocalDate, PillarDayScore> perDay, LocalDate to, String arrow
    ) {
        if (!"habit".equals(pillar.getKind()) || !"down".equals(arrow)) {
            return null;
        }
        Integer daysPerWeek = pillar.getRule().daysPerWeek();
        if (daysPerWeek == null) {
            return null;
        }
        int hits = 0;
        for (int i = 0; i < RECENT_WINDOW_DAYS; i++) {
            PillarDayScore score = perDay.get(to.minusDays(i));
            if (score != null && "hit".equals(score.status())) {
                hits++;
            }
        }
        return Math.max(0, daysPerWeek - hits);
    }

    private static Integer weeklyPct(Map<LocalDate, Double> points, LocalDate to) {
        List<Double> last7 = new ArrayList<>();
        for (int i = 0; i < RECENT_WINDOW_DAYS; i++) {
            Double v = points.get(to.minusDays(i));
            if (v != null) {
                last7.add(v);
            }
        }
        if (last7.isEmpty()) {
            return null;
        }
        double mean = last7.stream().mapToDouble(Double::doubleValue).average().orElseThrow();
        return (int) Math.round(mean * 100);
    }

    private static PillarDayStatus dotStatus(Double point) {
        if (point == null) {
            return PillarDayStatus.NO_DATA;
        }
        if (point >= DOT_HIT) {
            return PillarDayStatus.HIT;
        }
        if (point >= DOT_PARTIAL) {
            return PillarDayStatus.PARTIAL;
        }
        return PillarDayStatus.MISS;
    }

    // ==== conflicts (spec §5 step 7) ====

    private List<String> findConflicts(UUID userId, LifeGoalEntity goal, List<LifeGoalPillarEntity> activePillars) {
        if (activePillars.isEmpty()) {
            return List.of();
        }
        List<LifeGoalEntity> otherActiveGoals = goalRepository.findByCreatedByAndDeletedFalseOrderByCreatedAtDesc(userId)
            .stream().filter(g -> LifeGoalEntity.STATUS_ACTIVE.equals(g.getStatus()) && !g.getId().equals(goal.getId()))
            .toList();
        if (otherActiveGoals.isEmpty()) {
            return List.of();
        }
        // Prefetch once instead of re-querying every other goal's pillars per "mine" pillar (N×M).
        Map<UUID, List<LifeGoalPillarEntity>> theirPillarsByGoal = new LinkedHashMap<>();
        for (LifeGoalEntity other : otherActiveGoals) {
            theirPillarsByGoal.put(other.getId(), activePillars(other.getId()));
        }
        Set<String> messages = new LinkedHashSet<>();
        for (LifeGoalPillarEntity mine : activePillars) {
            if ("linked".equals(mine.getKind())) {
                continue;
            }
            Optional<SignalCatalogEntry> mineEntry = signalCatalog.find(mine.getSource());
            if (mineEntry.isEmpty()) {
                continue;
            }
            for (LifeGoalEntity other : otherActiveGoals) {
                for (LifeGoalPillarEntity theirs : theirPillarsByGoal.get(other.getId())) {
                    if ("linked".equals(theirs.getKind())) {
                        continue;
                    }
                    Optional<SignalCatalogEntry> theirEntry = signalCatalog.find(theirs.getSource());
                    if (theirEntry.isEmpty() || !theirEntry.get().id().equals(mineEntry.get().id())) {
                        continue;
                    }
                    if (isOppositeDirection(mine, theirs)) {
                        messages.add(mineEntry.get().label() + " · két cél ellentétes irányba húzza (" + other.getTitle() + ")");
                    }
                }
            }
        }
        return List.copyOf(messages);
    }

    private static boolean isOppositeDirection(LifeGoalPillarEntity a, LifeGoalPillarEntity b) {
        boolean comparatorGroupA = isComparatorKind(a.getKind());
        boolean comparatorGroupB = isComparatorKind(b.getKind());
        if (comparatorGroupA && comparatorGroupB) {
            String ca = a.getRule().comparator();
            String cb = b.getRule().comparator();
            return ca != null && cb != null && !ca.equals(cb);
        }
        boolean directionGroupA = isDirectionKind(a.getKind());
        boolean directionGroupB = isDirectionKind(b.getKind());
        if (directionGroupA && directionGroupB) {
            String da = a.getRule().direction();
            String db = b.getRule().direction();
            return da != null && db != null && !da.equals(db);
        }
        return false;
    }

    private static boolean isComparatorKind(String kind) {
        return "habit".equals(kind) || "average".equals(kind);
    }

    private static boolean isDirectionKind(String kind) {
        return "target".equals(kind) || "baseline".equals(kind);
    }

    // ==== shared plumbing ====

    private List<LifeGoalPillarEntity> activePillars(UUID goalId) {
        return pillarRepository.findByGoalIdAndDeletedFalseOrderByPositionAsc(goalId)
            .stream().filter(LifeGoalPillarEntity::isActive).toList();
    }

    private SignalWindow windowFor(UUID userId, LifeGoalPillarEntity pillar, LocalDate from, LocalDate to) {
        return sources.stream().filter(s -> s.supports(pillar.getSource())).findFirst()
            .map(s -> s.window(userId, pillar.getSource(), from, to))
            .orElseGet(() -> SignalWindow.of(Map.of()));
    }

    private void upsertPillarDay(LifeGoalPillarEntity pillar, LocalDate day, PillarDayScore score) {
        LifeGoalPillarDayEntity entity = pillarDayRepository.findByPillarIdAndDayAndDeletedFalse(pillar.getId(), day)
            .orElseGet(() -> {
                LifeGoalPillarDayEntity e = new LifeGoalPillarDayEntity();
                e.setCreatedBy(pillar.getCreatedBy());
                e.setPillarId(pillar.getId());
                e.setDay(day);
                return e;
            });
        save(entity, score);
    }

    private void save(LifeGoalPillarDayEntity entity, PillarDayScore score) {
        entity.setValue(score.value());
        entity.setTarget(score.target());
        entity.setBaseline(score.baseline());
        entity.setStatus(score.status());
        entity.setComputedAt(Instant.now());
        pillarDayRepository.save(entity);
    }
}
