package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.DayMovementResponse;
import io.mrkuhne.mezo.api.dto.Medal;
import io.mrkuhne.mezo.api.dto.MovementBlock;
import io.mrkuhne.mezo.api.dto.MovementBurned;
import io.mrkuhne.mezo.api.dto.MovementCardio;
import io.mrkuhne.mezo.api.dto.MovementHeart;
import io.mrkuhne.mezo.api.dto.MovementHeartPoint;
import io.mrkuhne.mezo.api.dto.MovementHeartZone;
import io.mrkuhne.mezo.api.dto.MovementComparison;
import io.mrkuhne.mezo.api.dto.MovementCrossEffect;
import io.mrkuhne.mezo.api.dto.MovementDaysResponse;
import io.mrkuhne.mezo.api.dto.MovementEffort;
import io.mrkuhne.mezo.api.dto.MovementEnergy;
import io.mrkuhne.mezo.api.dto.MovementExercise;
import io.mrkuhne.mezo.api.dto.MovementMuscle;
import io.mrkuhne.mezo.api.dto.MovementMuscular;
import io.mrkuhne.mezo.api.dto.MovementSet;
import io.mrkuhne.mezo.api.dto.WorkoutEnergy;
import io.mrkuhne.mezo.feature.train.config.TrainOwnerZoneProperties;
import io.mrkuhne.mezo.feature.train.entity.ExerciseCatalogEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseFeedbackEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseFeedbackRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.sport.SportMath;
import io.mrkuhne.mezo.feature.train.service.sport.SportReadService;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * „Aznapi mozgás” (mezo-r36n9.326, spec 2026-12-09): one day's logged gym and sport sessions joined with the day's
 * Health workouts, a shared summary and cross effects. The burned kcal is Kaja's own number (so the two pages never
 * disagree); unknown stays null. The numbers' rules live in {@link MovementMath}.
 */
@Service
@RequiredArgsConstructor
public class DayMovementService {

    private static final int MAX_RANGE_DAYS = 400;
    private static final int BASIS_DAYS = 28;
    private static final int SAME_TYPE_LOOKBACK_DAYS = 180;

    private final WorkoutSessionRepository workoutSessions;
    private final LinkedRows linkedRows;
    private final SportSessionRepository sportSessions;
    private final ExerciseSetRepository sets;
    private final ExerciseRepository exercises;
    private final ExerciseCatalogRepository catalog;
    private final ExerciseFeedbackRepository feedback;
    private final SetTonnage setTonnage;
    private final MedalService medals;
    private final WorkoutEnergyService energy;
    private final SportReadService sportRead;
    private final AthleteBodyPort athleteBody;
    private final ObjectProvider<DayMovementHealthPort> health;
    private final ObjectProvider<DayFuelPort> fuel;
    private final TrainOwnerZoneProperties zoneProperties;

    @Transactional(readOnly = true)
    public DayMovementResponse day(UUID user, LocalDate date) {
        ZoneId zone = zoneProperties.zoneId();
        List<WorkoutSessionEntity> gyms = workoutSessions.findDoneInstancesBetween(user, date, date);
        List<SportSessionEntity> sports =
            sportSessions.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(user, date, date);
        List<LoggedSession> logged = new ArrayList<>();
        gyms.forEach(g -> logged.add(LoggedSessionReadPort.gym(g)));
        sports.forEach(s -> logged.add(LoggedSessionReadPort.sport(s, zone)));
        DayMovementHealthPort port = health.getIfAvailable();
        DayMovementHealthPort.DayHealth dayHealth = port == null
            ? new DayMovementHealthPort.DayHealth(Map.of(), List.of()) : port.day(user, date, logged);

        GymFacts facts = gymFacts(user, gyms.stream().map(WorkoutSessionEntity::getId).toList());
        Optional<BigDecimal> weight = athleteBody.weightOnOrBefore(user, date);

        List<MovementBlock> blocks = new ArrayList<>();
        Map<UUID, List<Medal>> records = gyms.isEmpty() ? Map.of()
            : medals.forSessions(user, gyms.stream().map(WorkoutSessionEntity::getId).toList()).stream()
                .filter(m -> m.getTier() == Medal.TierEnum.RECORD && m.getWorkoutSessionId() != null)
                .collect(Collectors.groupingBy(Medal::getWorkoutSessionId));
        Map<UUID, List<Integer>> workloads = gyms.isEmpty() ? Map.of()
            : feedback.findByCreatedByAndWorkoutSessionIdIn(user, gyms.stream().map(WorkoutSessionEntity::getId).toList())
                .stream().filter(f -> f.getWorkload() != null)
                .collect(Collectors.groupingBy(ExerciseFeedbackEntity::getWorkoutSessionId,
                    Collectors.mapping(ExerciseFeedbackEntity::getWorkload, Collectors.toList())));
        for (WorkoutSessionEntity g : gyms) {
            blocks.add(gymBlock(user, g, facts, dayHealth.matched().get(g.getId()),
                records.getOrDefault(g.getId(), List.of()), workloads.getOrDefault(g.getId(), List.of())));
        }
        for (SportSessionEntity s : sports) {
            blocks.add(sportBlock(s, LoggedSessionReadPort.sport(s, zone), dayHealth.matched().get(s.getId())));
        }
        dayHealth.standalone().forEach(h -> blocks.add(healthBlock(h)));
        blocks.sort(Comparator.comparing(MovementBlock::getStartAt, Comparator.nullsLast(Comparator.naturalOrder())));
        Optional<Integer> maxHr = athleteBody.bodyAt(user, date).map(b -> MovementMath.maxHr(b.age()));
        if (port != null && maxHr.isPresent()) {
            for (MovementBlock b : blocks) {
                b.setHeart(heart(port, user, b, dayHealth, maxHr.get()));
            }
        }

        Optional<DayFuelPort.DayFuel> dayFuel = Optional.ofNullable(fuel.getIfAvailable())
            .flatMap(f -> f.fuel(user, date));
        MovementBurned burned = burned(dayFuel.map(DayFuelPort.DayFuel::burnedKcal).orElse(null), blocks);

        return new DayMovementResponse()
            .date(date)
            .workoutCount(blocks.size())
            .movementMinutes(blocks.stream().mapToInt(MovementBlock::getMinutes).sum())
            .burned(burned)
            .muscular(muscular(user, date, facts, weight))
            .cardio(cardio(user, date, blocks))
            .muscles(muscles(user, date, facts))
            .crossEffects(crossEffects(dayFuel.orElse(null), burned, !gyms.isEmpty()))
            .blocks(blocks);
    }

    @Transactional(readOnly = true)
    public MovementDaysResponse days(UUID user, LocalDate from, LocalDate to) {
        if (from.isAfter(to) || ChronoUnit.DAYS.between(from, to) > MAX_RANGE_DAYS) {
            throw new SystemRuntimeErrorException(SystemMessage.error("TRAIN_INVALID_DATE_RANGE").build());
        }
        Set<LocalDate> dates = new TreeSet<>(workoutSessions.findDoneInstanceDates(user, from, to));
        sportSessions.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(user, from, to)
            .forEach(s -> dates.add(s.getDate()));
        Optional.ofNullable(health.getIfAvailable()).ifPresent(p -> dates.addAll(p.workoutDates(user, from, to)));
        return new MovementDaysResponse().dates(new ArrayList<>(dates));
    }

    // ---- gym facts (one batched read for the day's instances) ----

    /** The day's working sets with their exercises and catalog rows, and each set's tonnage. */
    private record GymFacts(List<ExerciseSetEntity> sets, Map<UUID, ExerciseEntity> exercises,
                            Set<UUID> bodyweightCatalog, Map<UUID, BigDecimal> legTonnage) {

        List<ExerciseSetEntity> of(UUID sessionId) {
            return sets.stream().filter(s -> sessionId.equals(s.getWorkoutSessionId())).toList();
        }

        boolean isBodyweight(ExerciseEntity e) {
            return e != null && (MovementMath.isBodyweightFamily(e.getName())
                || e.getCatalogId() != null && bodyweightCatalog.contains(e.getCatalogId()));
        }
    }

    private GymFacts gymFacts(UUID user, List<UUID> sessionIds) {
        if (sessionIds.isEmpty()) {
            return new GymFacts(List.of(), Map.of(), Set.of(), Map.of());
        }
        List<ExerciseSetEntity> working = sets.findWorkingSetsInSessions(user, sessionIds);
        Map<UUID, ExerciseEntity> byId = exercises.findAllById(
                working.stream().map(ExerciseSetEntity::getExerciseId).filter(Objects::nonNull).collect(Collectors.toSet()))
            .stream().collect(Collectors.toMap(ExerciseEntity::getId, e -> e));
        Set<UUID> catalogIds = byId.values().stream().map(ExerciseEntity::getCatalogId).filter(Objects::nonNull)
            .collect(Collectors.toSet());
        Set<UUID> bodyweight = catalogIds.isEmpty() ? Set.of() : catalog.findAllById(catalogIds).stream()
            .filter(c -> "bodyweight".equals(c.getEquipment())).map(ExerciseCatalogEntity::getId)
            .collect(Collectors.toSet());
        return new GymFacts(working, byId, bodyweight, setTonnage.legTonnage(working));
    }

    private static long volume(List<ExerciseSetEntity> working, Map<UUID, BigDecimal> legTonnage) {
        return working.stream().map(s -> SetTonnage.of(s, legTonnage)).reduce(BigDecimal.ZERO, BigDecimal::add)
            .setScale(0, RoundingMode.HALF_UP).longValue();
    }

    // ---- blocks ----

    private MovementBlock gymBlock(UUID user, WorkoutSessionEntity g, GymFacts facts, HealthWorkoutView match,
                                   List<Medal> records, List<Integer> workloads) {
        LoggedSession flat = LoggedSessionReadPort.gym(g);
        List<ExerciseSetEntity> working = facts.of(g.getId());
        Optional<WorkoutEnergy> kcal = energy.energyOf(user, g);
        Set<String> recordNames = records.stream().map(Medal::getExerciseName).collect(Collectors.toSet());
        MovementBlock b = new MovementBlock()
            .id("gym:" + g.getId())
            .kind(MovementBlock.KindEnum.GYM)
            .title(g.getType())
            .startAt(odt(g.getStartedAt()))
            .endAt(odt(flat.end()))
            .activeSeconds(g.getActiveSeconds())
            .minutes(g.getActiveSeconds() != null && g.getActiveSeconds() > 0 ? g.getActiveSeconds() / 60 : flat.minutes())
            .energy(kcal.map(k -> new MovementEnergy().kcal(k.getKcal())
                .source(k.getSource() == WorkoutEnergy.SourceEnum.WATCH
                    ? MovementEnergy.SourceEnum.WATCH : MovementEnergy.SourceEnum.ESTIMATE)).orElse(null))
            .stars(g.getStars())
            .verdict(g.getVerdict())
            .volumeKg((int) volume(working, facts.legTonnage()))
            .records(records)
            .comparison(comparison(user, g, working, facts.legTonnage()))
            .effort(MovementMath.effort(working.stream().map(ExerciseSetEntity::getRir).toList(), workloads)
                .map(e -> new MovementEffort().score(e.score()).meanRir(BigDecimal.valueOf(e.meanRir())).nudge(e.nudge()))
                .orElse(null))
            .exercises(exercises(working, facts.exercises(), recordNames));
        return withHealth(b, match);
    }

    private static List<MovementExercise> exercises(List<ExerciseSetEntity> working, Map<UUID, ExerciseEntity> byId,
                                                    Set<String> recordNames) {
        Map<UUID, List<ExerciseSetEntity>> byExercise = working.stream()
            .collect(Collectors.groupingBy(ExerciseSetEntity::getExerciseId));
        return byExercise.entrySet().stream()
            .sorted(Comparator.comparing(e -> Optional.ofNullable(byId.get(e.getKey()))
                .map(ExerciseEntity::getOrderIndex).orElse(Integer.MAX_VALUE)))
            .map(e -> {
                ExerciseEntity ex = byId.get(e.getKey());
                String name = ex == null ? "" : ex.getName();
                return new MovementExercise()
                    .name(name)
                    .muscle(ex == null || ex.getMuscle() == null || ex.getMuscle().isBlank() ? null : ex.getMuscle())
                    .record(recordNames.contains(name))
                    .sets(e.getValue().stream().sorted(Comparator.comparingInt(ExerciseSetEntity::getSetIndex))
                        .map(s -> new MovementSet().weightKg(s.getWeightKg()).reps(s.getReps())).toList());
            }).toList();
    }

    /** Every day the done workout stands on: more than its own in a block that alternates two weeks (mezo-r36n9.593). */
    private List<UUID> daysOfWorkout(UUID user, WorkoutSessionEntity g) {
        return workoutSessions.findById(g.getTemplateSessionId())
            .map(day -> linkedRows.days(user, day).stream().map(WorkoutSessionEntity::getId).toList())
            .orElse(List.of(g.getTemplateSessionId()));
    }

    private MovementComparison comparison(UUID user, WorkoutSessionEntity g, List<ExerciseSetEntity> working,
                                          Map<UUID, BigDecimal> legTonnage) {
        Optional<WorkoutSessionEntity> prev = workoutSessions
            .findFirstByCreatedByAndTemplateSessionIdInAndStatusAndDateBeforeOrderByDateDescCreatedAtDesc(
                user, daysOfWorkout(user, g), "completed", g.getDate());
        if (prev.isEmpty() && g.getType() != null) {
            prev = workoutSessions
                .findFirstByCreatedByAndTypeAndStatusAndDateBetweenAndTemplateSessionIdIsNotNullOrderByDateDescCreatedAtDesc(
                    user, g.getType(), "completed", g.getDate().minusDays(SAME_TYPE_LOOKBACK_DAYS), g.getDate().minusDays(1));
        }
        if (prev.isEmpty()) {
            return null;
        }
        WorkoutSessionEntity p = prev.get();
        List<ExerciseSetEntity> before = sets.findWorkingSetsInSessions(user, List.of(p.getId()));
        long nowVolume = volume(working, legTonnage);
        long prevVolume = volume(before, setTonnage.legTonnage(before));
        int repsNow = working.stream().mapToInt(s -> s.getReps() == null ? 0 : s.getReps()).sum();
        int repsBefore = before.stream().mapToInt(s -> s.getReps() == null ? 0 : s.getReps()).sum();
        return new MovementComparison()
            .date(p.getDate())
            .volumePct(prevVolume == 0 ? null : (int) Math.round((nowVolume - prevVolume) * 100.0 / prevVolume))
            .repsDelta(repsNow - repsBefore)
            .minutesDelta(g.getActiveSeconds() == null || p.getActiveSeconds() == null ? null
                : (g.getActiveSeconds() - p.getActiveSeconds()) / 60);
    }

    private static MovementBlock sportBlock(SportSessionEntity s, LoggedSession flat, HealthWorkoutView match) {
        MovementEnergy kcal = null;
        if (match != null && match.kcal() != null && match.kcal() > 0) {
            kcal = new MovementEnergy().kcal(match.kcal()).source(MovementEnergy.SourceEnum.WATCH);
        } else if (s.getKcal() != null && s.getKcal() > 0) {
            kcal = new MovementEnergy().kcal(s.getKcal()).source(Boolean.TRUE.equals(s.getKcalIsEstimate())
                ? MovementEnergy.SourceEnum.ESTIMATE : MovementEnergy.SourceEnum.LOGGED);
        }
        MovementBlock b = new MovementBlock()
            .id("sport:" + s.getId())
            .kind(MovementBlock.KindEnum.SPORT)
            .activity(s.getSport())
            .startAt(odt(flat.start()))
            .endAt(odt(flat.end()))
            .minutes(s.getDurationMin() == null ? 0 : s.getDurationMin())
            .energy(kcal)
            .records(new ArrayList<>())
            .exercises(new ArrayList<>());
        return withHealth(b, match);
    }

    private static MovementBlock healthBlock(HealthWorkoutView h) {
        int minutes = h.start() != null && h.end() != null ? (int) Duration.between(h.start(), h.end()).toMinutes() : 0;
        MovementBlock b = new MovementBlock()
            .id("health:" + h.id())
            .kind(MovementBlock.KindEnum.HEALTH)
            .activity(h.activityType())
            .startAt(odt(h.start()))
            .endAt(odt(h.end()))
            .minutes(minutes)
            .energy(h.kcal() != null && h.kcal() > 0
                ? new MovementEnergy().kcal(h.kcal()).source(MovementEnergy.SourceEnum.WATCH) : null)
            .records(new ArrayList<>())
            .exercises(new ArrayList<>());
        return withHealth(b, h);
    }

    /** Device, heart summary and distance from the matched (or standalone) Health workout. */
    private static MovementBlock withHealth(MovementBlock b, HealthWorkoutView h) {
        if (h == null) {
            return b;
        }
        return b.device(MovementBlock.DeviceEnum.fromValue(h.device().name().toLowerCase(java.util.Locale.ROOT)))
            .avgHr(h.avgHr()).maxHr(h.maxHr()).distanceM(h.distanceM());
    }

    /**
     * The block's heart section: buckets inside the matched Health workout's span (else the block's own), zone seconds
     * and the first recovery after the end; null without any bucket.
     */
    private static MovementHeart heart(DayMovementHealthPort port, UUID user, MovementBlock b,
                                       DayMovementHealthPort.DayHealth dayHealth, int maxHr) {
        Instant from = b.getStartAt() == null ? null : b.getStartAt().toInstant();
        Instant to = b.getEndAt() == null ? null : b.getEndAt().toInstant();
        HealthWorkoutView match = matchOf(b, dayHealth);
        if (match != null && match.start() != null && match.end() != null) {
            from = match.start();
            to = match.end();
        }
        if (from == null || to == null || !to.isAfter(from)) {
            return null;
        }
        List<DayMovementHealthPort.HeartPoint> points = port.heartRate(user, from, to);
        if (points.isEmpty()) {
            return null;
        }
        int[] zones = MovementMath.zoneSeconds(points, from, to, maxHr);
        List<MovementHeartZone> zoneList = new ArrayList<>();
        for (int i = 0; i < zones.length; i++) {
            zoneList.add(new MovementHeartZone().zone(i + 1).seconds(zones[i]));
        }
        return new MovementHeart()
            .maxHr(maxHr)
            .points(points.stream().map(p -> new MovementHeartPoint().at(odt(p.at())).bpm(p.bpm())).toList())
            .zones(zoneList)
            .recovery1min(port.recoveryOneMinute(user, to).orElse(null));
    }

    private static HealthWorkoutView matchOf(MovementBlock b, DayMovementHealthPort.DayHealth dayHealth) {
        String id = b.getId();
        int colon = id.indexOf(':');
        try {
            UUID key = UUID.fromString(id.substring(colon + 1));
            if (id.startsWith("health:")) {
                return dayHealth.standalone().stream().filter(h -> key.equals(h.id())).findFirst().orElse(null);
            }
            return dayHealth.matched().get(key);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    // ---- summary ----

    private static MovementBurned burned(Integer kajaBurned, List<MovementBlock> blocks) {
        if (kajaBurned != null) {
            return new MovementBurned().kcal(kajaBurned).source(MovementBurned.SourceEnum.DAY);
        }
        List<Integer> known = blocks.stream().map(MovementBlock::getEnergy).filter(Objects::nonNull)
            .map(MovementEnergy::getKcal).toList();
        return known.isEmpty() ? null : new MovementBurned().kcal(known.stream().mapToInt(Integer::intValue).sum())
            .source(MovementBurned.SourceEnum.ESTIMATE);
    }

    private MovementMuscular muscular(UUID user, LocalDate date, GymFacts facts, Optional<BigDecimal> weight) {
        long volume = volume(facts.sets(), facts.legTonnage());
        long load = load(facts, weight);
        boolean usesBodyweight = facts.sets().stream().anyMatch(s -> facts.isBodyweight(facts.exercises().get(s.getExerciseId())));
        List<Long> basis = basisLoads(user, date, weight);
        Optional<Double> ratio = load > 0 ? MovementMath.loadRatio(load, basis) : Optional.empty();
        return new MovementMuscular()
            .volumeKg((int) volume)
            .loadKg((int) load)
            .ratio(ratio.map(BigDecimal::valueOf).orElse(null))
            .level(ratio.map(r -> BigDecimal.valueOf(MovementMath.loadLevel(r)).setScale(2, RoundingMode.HALF_UP))
                .orElse(null))
            .basisDays(basis.size())
            .bodyweightKnown(!usesBodyweight || weight.isPresent());
    }

    /** Volume plus the body-weight share of every rep of a body-weight exercise (unknown weight → volume only). */
    private static long load(GymFacts facts, Optional<BigDecimal> weight) {
        double bodyweight = weight.map(w -> facts.sets().stream()
            .filter(s -> facts.isBodyweight(facts.exercises().get(s.getExerciseId())))
            .mapToDouble(s -> w.doubleValue() * MovementMath.bodyweightShare(facts.exercises().get(s.getExerciseId())
                .getName()) * (s.getReps() == null ? 0 : s.getReps()))
            .sum()).orElse(0.0);
        return volume(facts.sets(), facts.legTonnage()) + Math.round(bodyweight);
    }

    /** The training days' loads in the 28 days before {@code date}, one batched read. */
    private List<Long> basisLoads(UUID user, LocalDate date, Optional<BigDecimal> weight) {
        List<WorkoutSessionEntity> before = workoutSessions.findDoneInstancesBetween(user, date.minusDays(BASIS_DAYS),
            date.minusDays(1));
        if (before.isEmpty()) {
            return List.of();
        }
        GymFacts all = gymFacts(user, before.stream().map(WorkoutSessionEntity::getId).toList());
        Map<UUID, LocalDate> dateOf = before.stream().collect(Collectors.toMap(WorkoutSessionEntity::getId,
            WorkoutSessionEntity::getDate));
        Map<LocalDate, List<ExerciseSetEntity>> byDate = new TreeMap<>(all.sets().stream()
            .collect(Collectors.groupingBy(s -> dateOf.get(s.getWorkoutSessionId()))));
        List<Long> out = new ArrayList<>();
        byDate.values().forEach(daySets -> out.add(load(new GymFacts(daySets, all.exercises(), all.bodyweightCatalog(),
            all.legTonnage()), weight)));
        return out;
    }

    private MovementCardio cardio(UUID user, LocalDate date, List<MovementBlock> blocks) {
        List<MovementBlock> withHeart = blocks.stream()
            .filter(b -> b.getHeart() != null || (b.getAvgHr() != null && b.getAvgHr() > 0)).toList();
        if (withHeart.isEmpty()) {
            return null;
        }
        Optional<AthleteBodyPort.AthleteBody> body = athleteBody.bodyAt(user, date);
        if (body.isEmpty()) {
            return null;
        }
        int maxHr = MovementMath.maxHr(body.get().age());
        // Samples win where a block has them (Σ zone minutes × zone); the average-HR rule covers the rest.
        int trimp = withHeart.stream().mapToInt(b -> b.getHeart() != null
            ? (int) Math.round(b.getHeart().getZones().stream()
                .mapToDouble(z -> z.getSeconds() / 60.0 * z.getZone()).sum())
            : MovementMath.trimpFromAverage(b.getAvgHr(), b.getMinutes(), maxHr)).sum();
        boolean fromSamples = withHeart.stream().anyMatch(b -> b.getHeart() != null);
        return new MovementCardio().trimp(trimp)
            .level(BigDecimal.valueOf(MovementMath.cardioLevel(trimp)).setScale(2, RoundingMode.HALF_UP))
            .fromSamples(fromSamples);
    }

    private List<MovementMuscle> muscles(UUID user, LocalDate date, GymFacts facts) {
        Map<String, Long> setsByMuscle = facts.sets().stream()
            .map(s -> facts.exercises().get(s.getExerciseId()))
            .filter(e -> e != null && e.getMuscle() != null && !e.getMuscle().isBlank())
            .collect(Collectors.groupingBy(ExerciseEntity::getMuscle, Collectors.counting()));
        List<MovementMuscle> out = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        for (SportMath.MuscleHeat h : sportRead.dayBody(user, date)) {
            seen.add(h.muscle());
            out.add(new MovementMuscle().muscle(h.muscle())
                .sets(setsByMuscle.getOrDefault(h.muscle(), 0L).intValue())
                .level(BigDecimal.valueOf(h.together()).setScale(2, RoundingMode.HALF_UP))
                .sportOnly(h.gymLoad() == 0 && h.sportLoad() > 0));
        }
        Map<String, Long> rest = new HashMap<>(setsByMuscle);
        rest.keySet().removeAll(seen);
        rest.forEach((m, n) -> out.add(new MovementMuscle().muscle(m).sets(n.intValue()).level(BigDecimal.ZERO)
            .sportOnly(false)));
        return out;
    }

    /**
     * Eaten vs burned when both are known; the protein note when a gym block trained muscle and the food side has a
     * protein target. Bedtime / tomorrow effects wait for the load and recovery engines (not landed).
     */
    private static List<MovementCrossEffect> crossEffects(DayFuelPort.DayFuel dayFuel, MovementBurned burned,
                                                          boolean trainedMuscle) {
        List<MovementCrossEffect> out = new ArrayList<>();
        if (dayFuel == null) {
            return out;
        }
        if (dayFuel.eatenKcal() > 0 && burned != null) {
            out.add(new MovementCrossEffect().kind(MovementCrossEffect.KindEnum.EATEN_BURNED)
                .eatenKcal(dayFuel.eatenKcal()).burnedKcal(burned.getKcal()));
        }
        if (trainedMuscle && dayFuel.proteinTargetG() > 0) {
            out.add(new MovementCrossEffect().kind(MovementCrossEffect.KindEnum.PROTEIN)
                .proteinG(dayFuel.proteinG()).proteinTargetG(dayFuel.proteinTargetG()));
        }
        return out;
    }

    private static OffsetDateTime odt(Instant instant) {
        return instant == null ? null : instant.atOffset(ZoneOffset.UTC);
    }
}
