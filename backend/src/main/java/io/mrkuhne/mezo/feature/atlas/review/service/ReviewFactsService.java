package io.mrkuhne.mezo.feature.atlas.review.service;

import io.mrkuhne.mezo.api.dto.DayCloseResponse;
import io.mrkuhne.mezo.api.dto.HabitChainStreak;
import io.mrkuhne.mezo.api.dto.JournalEntryResponse;
import io.mrkuhne.mezo.api.dto.Medal;
import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasEventEntity;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentPeriodReader;
import io.mrkuhne.mezo.feature.atlas.core.stats.AtlasStats;
import io.mrkuhne.mezo.feature.atlas.core.stats.Baseline;
import io.mrkuhne.mezo.feature.atlas.review.config.ReviewProperties;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.DayScorePoint;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.DiscoveryFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.EventFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.ExperimentFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.MedalFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.MetricFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.QuoteFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.RoutineFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.SessionFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.SignalFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.StreakFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.UpcomingFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewMetric;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewPeriod;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.DayScoreService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.dayclose.service.DayCloseService;
import io.mrkuhne.mezo.feature.habit.entity.HabitChainEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitChainRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDefRepository;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakService;
import io.mrkuhne.mezo.feature.journal.service.JournalService;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentEntity;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentResultJson;
import io.mrkuhne.mezo.feature.season.repository.SeasonExperimentRepository;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.service.LoggedSession;
import io.mrkuhne.mezo.feature.train.service.LoggedSessionReadPort;
import io.mrkuhne.mezo.feature.train.service.MedalService;
import io.mrkuhne.mezo.feature.train.service.RecoveryPeriodService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.OptionalDouble;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Reads the owner's data once for one period and condenses it into {@link ReviewFacts}: no wording, no model. The
 * period's data stops at the owner's today; days of a learning pause and domains the owner switched off for Atlas are
 * left out, and the facts say so. A year costs one series read per metric, never one per day.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_REVIEW_SWITCH, havingValue = "true")
public class ReviewFactsService {

    static final int[] STREAK_THRESHOLDS = {7, 14, 21, 30, 50, 100, 200, 365};
    static final int MIN_SCORE_SPREAD = 5;
    static final int MIN_SCORED_DAYS = 3;
    static final int MAX_STATE_DAYS = 120;
    static final String SEASON_DONE = SeasonExperimentEntity.STATUS_DONE;

    private final ReviewSeriesReader reader;
    private final LoggedSessionReadPort sessionPort;
    private final MedalService medals;
    private final RecoveryPeriodService recoveryPeriods;
    private final HabitChainRepository chainRepository;
    private final HabitDefRepository defRepository;
    private final HabitDayRepository habitDayRepository;
    private final ObjectProvider<HabitStreakService> streakService;
    private final ObjectProvider<JournalService> journalService;
    private final DayCloseService dayCloseService;
    private final PatternRepository patternRepository;
    private final PatternEventRepository patternEventRepository;
    private final ExperimentRepository experimentRepository;
    private final SeasonExperimentRepository seasonExperimentRepository;
    private final ObjectProvider<ExperimentPeriodReader> atlasExperiments;
    private final WorkoutWindowQueryService windows;
    private final LearningPauseService learningPause;
    private final AtlasDataUseService dataUse;
    private final AtlasEventService events;
    private final ReviewProperties properties;
    private final OwnerToday ownerToday;

    @Transactional(readOnly = true)
    public ReviewFacts gather(UUID owner, ReviewPeriod period, ReviewPeriod previous) {
        LocalDate today = ownerToday.today();
        ZoneId zone = ownerToday.zone();
        LocalDate from = period.from();
        LocalDate to = period.dataTo();
        Set<LocalDate> paused = to.isBefore(from) ? Set.of() : learningPause.pausedDays(owner, from.minusDays(properties.baselineDays()), to);
        Set<LocalDate> pausedInPeriod = paused.stream().filter(d -> !d.isBefore(from) && !d.isAfter(to)).collect(Collectors.toCollection(TreeSet::new));

        Set<String> switchedOff = new LinkedHashSet<>();
        for (String domain : List.of("sleep", "recovery", "training", "nutrition", "mood", "habits", "journal", "memory")) {
            if (!dataUse.allowed(owner, domain)) {
                switchedOff.add(domain);
            }
        }

        // ---- metrics ---------------------------------------------------------------------------------------
        List<MetricFact> metricFacts = new ArrayList<>();
        List<ReviewMetric> thin = new ArrayList<>();
        Set<LocalDate> dataDays = new TreeSet<>();
        Map<ReviewMetric, Map<LocalDate, Double>> allSeries = new LinkedHashMap<>();
        if (!to.isBefore(from)) {
            LocalDate spanFrom = min(previous.from(), from.minusDays(properties.baselineDays()));
            for (ReviewMetric metric : ReviewMetric.values()) {
                if (switchedOff.contains(metric.domain())) {
                    continue;
                }
                Map<LocalDate, Double> extended = reader.series(owner, metric, spanFrom, to);
                extended.keySet().removeIf(paused::contains);
                if (metric == ReviewMetric.LOAD && extended.values().stream().allMatch(v -> v == null || v == 0.0)) {
                    extended.clear(); // the load series reads 0 on every day without a logged session: that is no measurement
                }
                allSeries.put(metric, extended);
                MetricFact fact = metricFact(metric, extended, period, previous);
                if (fact != null) {
                    metricFacts.add(fact);
                    fact.series().keySet().forEach(dataDays::add);
                } else if (hasAny(extended, from, to)) {
                    thin.add(metric);
                }
            }
        }

        // ---- sessions --------------------------------------------------------------------------------------
        SessionFact sessions = null;
        Map<LocalDate, List<LoggedSession>> byDay = new TreeMap<>();
        if (!switchedOff.contains("training") && !to.isBefore(from)) {
            byDay = withoutDays(sessionPort.loggedSessionsByDay(owner, from, to, zone), paused);
            Map<LocalDate, List<LoggedSession>> prevByDay = withoutDays(
                sessionPort.loggedSessionsByDay(owner, previous.from(), previous.to(), zone), paused);
            Map<LocalDate, Integer> counts = new TreeMap<>();
            int minutes = 0;
            int count = 0;
            for (Map.Entry<LocalDate, List<LoggedSession>> e : byDay.entrySet()) {
                counts.put(e.getKey(), e.getValue().size());
                count += e.getValue().size();
                minutes += e.getValue().stream().mapToInt(LoggedSession::minutes).sum();
                dataDays.add(e.getKey());
            }
            int prevCount = prevByDay.values().stream().mapToInt(List::size).sum();
            int prevMinutes = prevByDay.values().stream().flatMap(List::stream).mapToInt(LoggedSession::minutes).sum();
            sessions = new SessionFact(count, minutes, counts.size(), prevCount, prevMinutes, counts);
        }

        // ---- day scores, best and hardest day ----------------------------------------------------------------
        List<DayScorePoint> scorePoints = new ArrayList<>();
        boolean scoresAllowed = !switchedOff.contains("sleep") && !switchedOff.contains("nutrition") && !switchedOff.contains("training");
        LocalDate scoreTo = to.isBefore(today) ? to : today.minusDays(1);
        if (scoresAllowed && period.dataDays() <= properties.dayScoreMaxDays() && !scoreTo.isBefore(from)) {
            for (DayScoreService.DayScore s : reader.dayScores(owner, from, scoreTo)) {
                if (s.score() != null && !paused.contains(s.date())) {
                    scorePoints.add(new DayScorePoint(s.date(), s.score()));
                }
            }
        }

        // ---- events ------------------------------------------------------------------------------------------
        List<EventFact> eventFacts = new ArrayList<>();
        addBestAndHardest(eventFacts, scorePoints);
        List<MedalFact> medalFacts = new ArrayList<>();
        if (!switchedOff.contains("training") && !to.isBefore(from)) {
            for (Medal m : medals.list(owner)) {
                if ("RECORD".equals(String.valueOf(m.getTier())) && !m.getDate().isBefore(from) && !m.getDate().isAfter(to)
                    && !paused.contains(m.getDate())) {
                    medalFacts.add(new MedalFact(m.getDate(), String.valueOf(m.getType()), m.getExerciseName(),
                        m.getValue() == null ? 0 : m.getValue().doubleValue(), String.valueOf(m.getUnit())));
                    eventFacts.add(new EventFact("record", m.getDate(), null, m.getExerciseName(),
                        m.getValue() == null ? null : m.getValue().doubleValue()));
                }
            }
            medalFacts.sort(Comparator.comparing(MedalFact::date).thenComparing(MedalFact::exercise).thenComparing(MedalFact::type));
        }
        if (!to.isBefore(from) && !switchedOff.contains("recovery")) {
            addRecoveryPeriods(owner, from, to, eventFacts);
        }
        addGaps(dataDays, from, to, eventFacts);

        // ---- routines ----------------------------------------------------------------------------------------
        List<RoutineFact> routineFacts = new ArrayList<>();
        List<StreakFact> streakFacts = new ArrayList<>();
        if (!switchedOff.contains("habits") && !to.isBefore(from)) {
            routines(owner, period, previous, paused, routineFacts, streakFacts, eventFacts);
            routineFacts.forEach(r -> r.states().entrySet().stream().filter(e -> "done".equals(e.getValue()))
                .forEach(e -> dataDays.add(e.getKey())));
        }

        // ---- reflection --------------------------------------------------------------------------------------
        List<QuoteFact> quotes = new ArrayList<>();
        if (!switchedOff.contains("journal") && !to.isBefore(from)) {
            quotes.addAll(quotes(owner, from, to, paused));
            quotes.forEach(q -> dataDays.add(q.date()));
        }

        // ---- discoveries and experiments ---------------------------------------------------------------------
        List<DiscoveryFact> discoveryFacts = switchedOff.contains("memory") || to.isBefore(from)
            ? List.of() : discoveries(owner, from, to, zone);
        List<ExperimentFact> experimentFacts = to.isBefore(from) ? List.of() : experiments(owner, from, to);

        eventFacts.sort(Comparator.comparing(EventFact::date).thenComparing(EventFact::type).thenComparing(e -> Objects.toString(e.subject(), "")));

        UpcomingFact upcoming = upcoming(owner, period, today, metricFacts, switchedOff);
        return new ReviewFacts(period, previous, dataDays.size(), metricFacts, new ArrayList<>(switchedOff), thin, sessions,
            scorePoints, eventFacts, medalFacts, streakFacts, discoveryFacts, experimentFacts, routineFacts, quotes,
            upcoming, pausedInPeriod.size());
    }

    // ---- metrics -------------------------------------------------------------------------------------------------

    private MetricFact metricFact(ReviewMetric metric, Map<LocalDate, Double> extended, ReviewPeriod period, ReviewPeriod previous) {
        Map<LocalDate, Double> cur = slice(extended, period.from(), period.dataTo());
        Map<LocalDate, Double> prev = slice(extended, previous.from(), previous.to());
        int n = cur.size();
        double coverage = (double) n / Math.max(1, period.dataDays());
        if (n < properties.minDays() || coverage < properties.minCoverage()) {
            return null;
        }
        double mean = AtlasStats.mean(cur.values()).orElse(0);
        OptionalDouble prevMean = AtlasStats.mean(prev.values());
        Double changePct = null;
        String direction = "flat";
        if (prevMean.isPresent() && prev.size() >= properties.minDays()) {
            double pm = prevMean.getAsDouble();
            if (pm != 0) {
                changePct = (mean - pm) / Math.abs(pm) * 100.0;
            }
            double rel = changePct != null ? changePct : (mean - pm) * 100.0;
            direction = Math.abs(rel) < properties.flatPercent() ? "flat" : (mean > pm ? "up" : "down");
        }
        Double standardized = null;
        if (prev.size() >= 5 && cur.size() >= 5) {
            List<Double> pooled = new ArrayList<>(cur.values());
            pooled.addAll(prev.values());
            OptionalDouble sd = AtlasStats.sampleSd(pooled);
            if (sd.isPresent() && sd.getAsDouble() > 0 && prevMean.isPresent()) {
                standardized = (mean - prevMean.getAsDouble()) / sd.getAsDouble();
            }
        }
        Baseline baseline = AtlasStats.baseline(extended, period.from(), properties.baselineDays());
        String standing = "unknown";
        Double z = null;
        if (baseline.n() >= 7 && baseline.mean().isPresent() && baseline.sd().isPresent()) {
            OptionalDouble zs = AtlasStats.zScore(mean, baseline.mean().getAsDouble(), baseline.sd().getAsDouble());
            if (zs.isPresent()) {
                z = zs.getAsDouble();
                standing = z >= properties.standingBand() ? "above" : (z <= -properties.standingBand() ? "below" : "within");
            }
        }
        return new MetricFact(metric, n, coverage, mean, prev.size(), prevMean.isPresent() ? prevMean.getAsDouble() : null,
            changePct, direction, standing, baseline.mean().isPresent() ? baseline.mean().getAsDouble() : null,
            baseline.sd().isPresent() ? baseline.sd().getAsDouble() : null, baseline.n(), standardized, z, cur, prev,
            (double) prev.size() / Math.max(1, previous.days()));
    }

    private static Map<LocalDate, Double> slice(Map<LocalDate, Double> series, LocalDate from, LocalDate to) {
        Map<LocalDate, Double> out = new TreeMap<>();
        series.forEach((d, v) -> {
            if (v != null && Double.isFinite(v) && !d.isBefore(from) && !d.isAfter(to)) {
                out.put(d, v);
            }
        });
        return out;
    }

    private static boolean hasAny(Map<LocalDate, Double> series, LocalDate from, LocalDate to) {
        return series.keySet().stream().anyMatch(d -> !d.isBefore(from) && !d.isAfter(to));
    }

    private static LocalDate min(LocalDate a, LocalDate b) {
        return a.isBefore(b) ? a : b;
    }

    private static Map<LocalDate, List<LoggedSession>> withoutDays(Map<LocalDate, List<LoggedSession>> byDay, Set<LocalDate> paused) {
        Map<LocalDate, List<LoggedSession>> out = new TreeMap<>(byDay);
        out.keySet().removeIf(paused::contains);
        return out;
    }

    // ---- events ---------------------------------------------------------------------------------------------------

    private void addBestAndHardest(List<EventFact> out, List<DayScorePoint> points) {
        if (points.size() < MIN_SCORED_DAYS) {
            return;
        }
        DayScorePoint best = points.stream().max(Comparator.comparingInt(DayScorePoint::score).thenComparing(DayScorePoint::date, Comparator.reverseOrder())).orElseThrow();
        DayScorePoint hardest = points.stream().min(Comparator.comparingInt(DayScorePoint::score).thenComparing(DayScorePoint::date)).orElseThrow();
        if (best.score() - hardest.score() < MIN_SCORE_SPREAD) {
            return;
        }
        out.add(new EventFact("best_day", best.date(), null, null, (double) best.score()));
        out.add(new EventFact("hardest_day", hardest.date(), null, null, (double) hardest.score()));
    }

    private void addRecoveryPeriods(UUID owner, LocalDate from, LocalDate to, List<EventFact> out) {
        Map<LocalDate, RecoveryPeriodEntity> days = recoveryPeriods.protectedDays(owner, from, to);
        Map<UUID, List<LocalDate>> byPeriod = new LinkedHashMap<>();
        Map<UUID, RecoveryPeriodEntity> entities = new HashMap<>();
        new TreeMap<>(days).forEach((d, p) -> {
            byPeriod.computeIfAbsent(p.getId(), k -> new ArrayList<>()).add(d);
            entities.put(p.getId(), p);
        });
        byPeriod.forEach((id, list) -> {
            RecoveryPeriodEntity p = entities.get(id);
            out.add(new EventFact("recovery", list.getFirst(), list.getLast(), p.getCategory().name().toLowerCase(), (double) list.size()));
        });
    }

    private void addGaps(Set<LocalDate> dataDays, LocalDate from, LocalDate to, List<EventFact> out) {
        if (dataDays.size() < 2) {
            return;
        }
        List<LocalDate> sorted = new ArrayList<>(new TreeSet<>(dataDays));
        for (int i = 1; i < sorted.size(); i++) {
            long missing = ChronoUnit.DAYS.between(sorted.get(i - 1), sorted.get(i)) - 1;
            if (missing >= properties.gapDays()) {
                out.add(new EventFact("gap", sorted.get(i - 1).plusDays(1), sorted.get(i).minusDays(1), null, (double) missing));
            }
        }
    }

    // ---- routines -------------------------------------------------------------------------------------------------

    private void routines(UUID owner, ReviewPeriod period, ReviewPeriod previous, Set<LocalDate> paused,
                          List<RoutineFact> routineFacts, List<StreakFact> streakFacts, List<EventFact> eventOut) {
        LocalDate from = period.from();
        LocalDate to = period.dataTo();
        List<HabitChainEntity> chains = chainRepository.findByCreatedByAndDeletedFalseOrderByPositionAsc(owner).stream()
            .filter(c -> Boolean.TRUE.equals(c.getActive())).toList();
        if (chains.isEmpty()) {
            return;
        }
        Map<UUID, List<String>> keysByChain = defRepository.findByCreatedByAndDeletedFalseOrderByPositionAsc(owner).stream()
            .filter(d -> Boolean.TRUE.equals(d.getActive()))
            .collect(Collectors.groupingBy(HabitDefEntity::getChainId, Collectors.mapping(HabitDefEntity::getHabitKey, Collectors.toList())));
        LocalDate readFrom = min(previous.from(), from.minusDays(90));
        Map<String, Map<LocalDate, HabitDayEntity>> rows = new HashMap<>();
        for (HabitDayEntity r : habitDayRepository.findByCreatedByAndHabitDateBetween(owner, readFrom, to)) {
            rows.computeIfAbsent(r.getHabitKey(), k -> new HashMap<>()).put(r.getHabitDate(), r);
        }
        Set<LocalDate> protectedDays = recoveryPeriods.fuelDays(owner, from, to).keySet();
        HabitStreakService streaks = streakService.getIfAvailable();
        Map<String, Integer> streakEnd = streakMap(streaks, owner, to);
        Map<String, Integer> streakStart = streakMap(streaks, owner, from.minusDays(1));

        List<RoutineFact> all = new ArrayList<>();
        for (HabitChainEntity chain : chains) {
            List<String> keys = keysByChain.getOrDefault(chain.getId(), List.of());
            if (keys.isEmpty()) {
                continue;
            }
            Map<LocalDate, String> states = new TreeMap<>();
            int done = 0;
            int planned = 0;
            for (LocalDate d = from; !d.isAfter(to); d = d.plusDays(1)) {
                if (protectedDays.contains(d) || paused.contains(d)) {
                    states.put(d, "skipped");
                    continue;
                }
                planned++;
                if (chainDone(keys, rows, d)) {
                    done++;
                    states.put(d, "done");
                } else {
                    states.put(d, "missed");
                }
            }
            int prevDone = 0;
            LocalDate lastPrevDone = null;
            for (LocalDate d = previous.from(); !d.isAfter(previous.to()); d = d.plusDays(1)) {
                if (!paused.contains(d) && chainDone(keys, rows, d)) {
                    prevDone++;
                    lastPrevDone = d;
                }
            }
            LocalDate firstEver = null;
            for (LocalDate d = readFrom; !d.isAfter(to); d = d.plusDays(1)) {
                if (chainDone(keys, rows, d)) {
                    firstEver = d;
                    break;
                }
            }
            if (done > 0 && firstEver != null && !firstEver.isBefore(from) && prevDone == 0 && !hasDoneBetween(keys, rows, readFrom, from.minusDays(1))) {
                eventOut.add(new EventFact("routine_started", firstEver, null, chain.getTitle(), null));
            }
            if (done == 0 && prevDone >= 3 && lastPrevDone != null) {
                eventOut.add(new EventFact("routine_lapsed", lastPrevDone, null, chain.getTitle(), (double) prevDone));
            }
            int end = streakEnd.getOrDefault(chain.getChainKey(), 0);
            int start = streakStart.getOrDefault(chain.getChainKey(), 0);
            for (int i = STREAK_THRESHOLDS.length - 1; i >= 0; i--) {
                int t = STREAK_THRESHOLDS[i];
                if (end >= t && start < t) {
                    streakFacts.add(new StreakFact(chain.getTitle(), end));
                    break;
                }
            }
            if (done > 0 || prevDone > 0) {
                all.add(new RoutineFact(chain.getTitle(), done, planned, end, states.size() <= MAX_STATE_DAYS ? states : Map.of()));
            }
        }
        all.stream().sorted(Comparator.comparingInt(RoutineFact::doneDays).reversed().thenComparing(RoutineFact::name))
            .limit(properties.maxRoutines()).forEach(routineFacts::add);
    }

    private static boolean chainDone(List<String> keys, Map<String, Map<LocalDate, HabitDayEntity>> rows, LocalDate d) {
        for (String key : keys) {
            HabitDayEntity r = rows.getOrDefault(key, Map.of()).get(d);
            if (r == null || !HabitDayEntity.STATUS_DONE.equals(r.getStatus())) {
                return false;
            }
        }
        return true;
    }

    private static boolean hasDoneBetween(List<String> keys, Map<String, Map<LocalDate, HabitDayEntity>> rows, LocalDate from, LocalDate to) {
        for (LocalDate d = from; !d.isAfter(to); d = d.plusDays(1)) {
            if (chainDone(keys, rows, d)) {
                return true;
            }
        }
        return false;
    }

    private static Map<String, Integer> streakMap(HabitStreakService service, UUID owner, LocalDate asOf) {
        Map<String, Integer> out = new HashMap<>();
        if (service == null) {
            return out;
        }
        for (HabitChainStreak c : service.streaks(owner, asOf).getChains()) {
            out.put(c.getChainKey(), c.getStreakDays() == null ? 0 : c.getStreakDays());
        }
        return out;
    }

    // ---- reflection -----------------------------------------------------------------------------------------------

    private List<QuoteFact> quotes(UUID owner, LocalDate from, LocalDate to, Set<LocalDate> paused) {
        List<QuoteFact> all = new ArrayList<>();
        Set<String> seen = new LinkedHashSet<>();
        JournalService journal = journalService.getIfAvailable();
        if (journal != null) {
            for (JournalEntryResponse e : journal.list(owner, from, to)) {
                Instant created = e.getCreatedAt() == null ? null : e.getCreatedAt().toInstant();
                if (!paused.contains(e.getOccurredOn()) && !learningPause.isPausedNote(owner, "journal_entry", e.getId(), created, e.getOccurredOn())
                    && e.getText() != null && !e.getText().isBlank() && seen.add(e.getText().strip())) {
                    all.add(new QuoteFact(e.getOccurredOn(), "journal", e.getText().strip()));
                }
            }
        }
        LocalDate dcFrom = from.isBefore(to.minusDays(90)) ? to.minusDays(90) : from;
        for (DayCloseResponse c : dayCloseService.list(owner, dcFrom, to)) {
            String text = c.getJournalText();
            Instant closed = c.getClosedAt() == null ? null : c.getClosedAt().toInstant();
            if (!paused.contains(c.getDate()) && !learningPause.isPausedNote(owner, "day_close", null, closed, c.getDate())
                && text != null && !text.isBlank() && seen.add(text.strip())) {
                all.add(new QuoteFact(c.getDate(), "day_close", text.strip()));
            }
        }
        all.sort(Comparator.comparing(QuoteFact::date).reversed().thenComparing(QuoteFact::source));
        List<QuoteFact> limited = new ArrayList<>(all.subList(0, Math.min(all.size(), properties.maxQuotes())));
        limited.sort(Comparator.comparing(QuoteFact::date).thenComparing(QuoteFact::source));
        return limited.stream().map(q -> new QuoteFact(q.date(), q.source(), cut(q.text(), properties.quoteChars()))).toList();
    }

    static String cut(String text, int max) {
        String flat = text.replaceAll("\\s+", " ").strip();
        if (flat.length() <= max) {
            return flat;
        }
        int end = flat.lastIndexOf(' ', max);
        return flat.substring(0, end > max / 2 ? end : max).strip() + "…";
    }

    // ---- discoveries and experiments ------------------------------------------------------------------------------

    private List<DiscoveryFact> discoveries(UUID owner, LocalDate from, LocalDate to, ZoneId zone) {
        Instant start = from.atStartOfDay(zone).toInstant();
        Instant end = to.plusDays(1).atStartOfDay(zone).toInstant();
        Map<UUID, PatternEntity> patterns = patternRepository.findByCreatedByAndDeletedFalseOrderByLastDetectedAtDesc(owner).stream()
            .filter(p -> PatternEntity.KIND_STATISTICAL.equals(p.getKind()))
            .collect(Collectors.toMap(PatternEntity::getId, p -> p, (a, b) -> a, LinkedHashMap::new));
        Map<UUID, DiscoveryFact> out = new LinkedHashMap<>();
        for (PatternEntity p : patterns.values()) {
            Instant created = p.getCreatedAt();
            if (created != null && !created.isBefore(start) && created.isBefore(end)
                && !PatternEntity.STATUS_REJECTED.equals(p.getStatus()) && !PatternEntity.STATUS_TRIVIAL.equals(p.getStatus())) {
                out.put(p.getId(), fact(p, "listable", created.atZone(zone).toLocalDate()));
            }
        }
        List<PatternEventEntity> answers = patternEventRepository
            .findByCreatedByAndKindInAndOccurredAtGreaterThanEqualAndOccurredAtLessThanAndDeletedFalse(owner,
                List.of(PatternEventEntity.KIND_CONFIRMED, PatternEventEntity.KIND_REJECTED, PatternEventEntity.KIND_MONITORING), start, end);
        answers.sort(Comparator.comparing(PatternEventEntity::getOccurredAt));
        for (PatternEventEntity e : answers) {
            PatternEntity p = patterns.get(e.getPatternId());
            if (p != null) {
                out.put(p.getId(), fact(p, e.getKind(), e.getOccurredAt().atZone(zone).toLocalDate()));
            }
        }
        Collection<AtlasEventEntity> news = events.recent(owner, Set.of(AtlasEventService.DISCOVERY_NEW), start, end);
        for (AtlasEventEntity ev : news) {
            PatternEntity p = ev.getObjectId() == null ? null : patterns.get(ev.getObjectId());
            if (p != null && !out.containsKey(p.getId())) {
                out.put(p.getId(), fact(p, "listable", ev.getOccurredAt().atZone(zone).toLocalDate()));
            }
        }
        return out.values().stream().sorted(Comparator.comparing(DiscoveryFact::date).thenComparing(DiscoveryFact::title)).toList();
    }

    private static DiscoveryFact fact(PatternEntity p, String state, LocalDate date) {
        return new DiscoveryFact(p.getId(), p.getOrigin(), p.getTitle(), state,
            p.getR() == null ? null : p.getR().doubleValue(), p.getN(), date);
    }

    private List<ExperimentFact> experiments(UUID owner, LocalDate from, LocalDate to) {
        List<ExperimentFact> out = new ArrayList<>();
        for (ExperimentEntity e : experimentRepository.findByCreatedByAndStatusOrderByGeneratedAtDesc(owner, ExperimentEntity.STATUS_COMPLETED)) {
            if (e.getStartDate() == null || e.getTotalDays() == null) {
                continue;
            }
            LocalDate end = e.getStartDate().plusDays(e.getTotalDays() - 1L);
            if (end.isBefore(from) || end.isAfter(to)) {
                continue;
            }
            int yes = e.getYesDays() == null ? 0 : e.getYesDays();
            int no = e.getNoDays() == null ? 0 : e.getNoDays();
            Double adherence = e.getTotalDays() > 0 ? Math.min(1.0, (double) (yes + no) / e.getTotalDays()) : null;
            String decision = ExperimentEntity.DECISION_KEPT.equals(e.getDecision()) ? "keep"
                : ExperimentEntity.DECISION_DROPPED.equals(e.getDecision()) ? "drop" : "none";
            List<SignalFact> signals = List.of(new SignalFact(e.getMetricKey(),
                e.getNoMean() == null ? null : e.getNoMean().doubleValue(),
                e.getYesMean() == null ? null : e.getYesMean().doubleValue(), no, yes, null));
            out.add(new ExperimentFact(e.getId(), "proactive", e.getTitle(), e.getHypothesis(), e.getStartDate(), end,
                proactiveVerdict(e.getVerdict()), adherence, decision, e.getMetricKey(), signals));
        }
        for (SeasonExperimentEntity e : seasonExperimentRepository.findByCreatedByAndStatus(owner, SEASON_DONE)) {
            LocalDate end = e.getFinishedOn();
            if (end == null || end.isBefore(from) || end.isAfter(to)) {
                continue;
            }
            SeasonExperimentResultJson r = e.getResult();
            List<SignalFact> signals = new ArrayList<>();
            if (r != null) {
                for (SeasonExperimentResultJson.Signal s : r.signalsOrEmpty()) {
                    signals.add(new SignalFact(s.key(), s.before(), s.after(), s.nBefore(), s.nAfter(), s.cliffsDelta()));
                }
            }
            Double adherence = e.getLengthDays() != null && e.getLengthDays() > 0 && e.getMarkedDays() != null
                ? Math.min(1.0, (double) e.getMarkedDays().size() / e.getLengthDays()) : null;
            out.add(new ExperimentFact(e.getId(), "season", e.getTitle(), e.getReason(), e.getStartDate(), end,
                seasonVerdict(r), adherence, e.isKept() ? "keep" : "none", signals.isEmpty() ? null : signals.getFirst().key(), signals));
        }
        // the owner's personal experiments (their own store); absent when that capability is switched off
        ExperimentPeriodReader atlas = atlasExperiments.getIfAvailable();
        if (atlas != null) {
            for (ExperimentPeriodReader.Finished e : atlas.finishedWithin(owner, from, to)) {
                List<SignalFact> signals = e.signals().stream()
                    .map(s -> new SignalFact(s.key(), s.before(), s.after(), s.nBefore(), s.nAfter(), s.cliffsDelta())).toList();
                out.add(new ExperimentFact(e.id(), "atlas", e.title(), e.hypothesis(), e.from(), e.to(), reviewVerdict(e.verdict()),
                    e.adherence(), e.decision() == null ? "none" : e.decision(), e.metric(), signals));
            }
        }
        out.sort(Comparator.comparing(ExperimentFact::to).thenComparing(ExperimentFact::title));
        return out;
    }

    /** A personal experiment's verdict in the review's words; the ones a review has no sentence for read inconclusive. */
    private static String reviewVerdict(String verdict) {
        if (verdict == null) {
            return "inconclusive";
        }
        return switch (verdict) {
            case "supported", "not_supported", "no_change", "insufficient_data", "not_followed" -> verdict;
            default -> "inconclusive";
        };
    }

    static String proactiveVerdict(String verdict) {
        if (verdict == null) {
            return "inconclusive";
        }
        return switch (verdict) {
            case ExperimentEntity.VERDICT_BETTER -> "supported";
            case ExperimentEntity.VERDICT_WORSE -> "not_supported";
            case ExperimentEntity.VERDICT_SAME -> "no_change";
            case ExperimentEntity.VERDICT_INSUFFICIENT -> "insufficient_data";
            default -> "inconclusive";
        };
    }

    static String seasonVerdict(SeasonExperimentResultJson r) {
        if (r == null || r.verdict() == null) {
            return "inconclusive";
        }
        return switch (r.verdict()) {
            case "clear" -> r.signalsOrEmpty().stream().anyMatch(s -> s.clear() && Boolean.FALSE.equals(s.better()))
                && r.signalsOrEmpty().stream().noneMatch(s -> s.clear() && Boolean.TRUE.equals(s.better())) ? "not_supported" : "supported";
            case "none" -> "no_change";
            case "insufficient" -> "insufficient_data";
            default -> "inconclusive";
        };
    }

    // ---- what lies ahead --------------------------------------------------------------------------------------------

    private UpcomingFact upcoming(UUID owner, ReviewPeriod period, LocalDate today, List<MetricFact> metrics, Set<String> switchedOff) {
        if (period.to().isBefore(today.minusDays(properties.upcomingMaxAgeDays()))) {
            return null;
        }
        LocalDate start = period.to().plusDays(1).isAfter(today) ? period.to().plusDays(1) : today;
        LocalDate end = start.plusDays(properties.upcomingDays() - 1L);
        int planned = 0;
        if (!switchedOff.contains("training")) {
            for (List<WorkoutWindowQueryService.Window> day : windows.windowsFor(owner, start, end).values()) {
                planned += (int) day.stream().filter(w -> !w.done()).count();
            }
        }
        List<String> running = new ArrayList<>();
        experimentRepository.findByCreatedByAndStatusOrderByGeneratedAtDesc(owner, ExperimentEntity.STATUS_ACTIVE)
            .forEach(e -> running.add(e.getTitle()));
        seasonExperimentRepository.findByCreatedByAndStatus(owner, SeasonExperimentEntity.STATUS_RUNNING)
            .forEach(e -> running.add(e.getTitle()));
        MetricFact weakest = metrics.stream()
            .filter(m -> m.metric().higherIsBetter() != null && m.zOfMean() != null && "below".equals(orientedStanding(m)))
            .min(Comparator.comparingDouble(ReviewFactsService::orientedZ)).orElse(null);
        if (planned == 0 && running.isEmpty() && weakest == null) {
            return null;
        }
        return new UpcomingFact(start, end, planned, running, weakest == null ? null : weakest.metric(),
            weakest == null ? null : orientedStanding(weakest));
    }

    static double orientedZ(MetricFact m) {
        double z = m.zOfMean() == null ? 0 : m.zOfMean();
        return Boolean.FALSE.equals(m.metric().higherIsBetter()) ? -z : z;
    }

    private String orientedStanding(MetricFact m) {
        double z = orientedZ(m);
        return z <= -properties.standingBand() ? "below" : (z >= properties.standingBand() ? "above" : "within");
    }
}
