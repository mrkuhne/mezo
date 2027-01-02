package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.api.dto.CheckInResponse;
import io.mrkuhne.mezo.api.dto.DayMarkerResponse;
import io.mrkuhne.mezo.api.dto.MealResponse;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInService;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.DaytimeSleepService;
import io.mrkuhne.mezo.feature.boop.config.BoopProperties;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Activity;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Eaten;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Inputs;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Nap;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Pulse;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Water;
import io.mrkuhne.mezo.feature.boop.service.NightFacts.Night;
import io.mrkuhne.mezo.feature.daymarker.service.DayMarkerService;
import io.mrkuhne.mezo.feature.meal.repository.WaterLogRepository;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import io.mrkuhne.mezo.feature.train.service.LoggedSession;
import io.mrkuhne.mezo.feature.train.service.LoggedSessionReadPort;
import io.mrkuhne.mezo.feature.train.service.SportKindNames;
import io.mrkuhne.mezo.feature.train.service.sport.SportWorkoutKinds;
import io.mrkuhne.mezo.feature.wearable.config.WearableProperties;
import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.feature.wearable.repository.HealthSampleRepository;
import io.mrkuhne.mezo.feature.wearable.repository.WearableWorkoutRepository;
import io.mrkuhne.mezo.feature.wearable.service.WorkoutOverlap;
import io.mrkuhne.mezo.feature.wearable.service.WorkoutReconciler;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Stream;
import org.springframework.stereotype.Component;

/** Collects what is known of the day and the evening before a night (mezo-r36n9.595); {@link NightEvening} decides. */
@Component
class NightEveningReader {

    private static final String HEART_RATE = "heart_rate";
    /** His usual evening and bedtime come from the nights of this many days before. */
    private static final int USUAL_DAYS = 14;
    private static final int USUAL_BEDS = 3;
    private static final int USUAL_EVENINGS = 5;
    /** Under half an hour of readings an evening does not count as measured. */
    private static final int EVENING_READINGS = 6;
    /** A shorter recorded workout is a walk to the shop. */
    private static final int MIN_WORKOUT_MIN = 10;

    private final LoggedSessionReadPort sessions;
    private final RunSessionLogRepository runs;
    private final WearableWorkoutRepository workouts;
    private final WorkoutReconciler reconciler;
    private final HealthSampleRepository samples;
    private final FuelDayService fuelDays;
    private final WaterLogRepository water;
    private final DayMarkerService markers;
    private final CheckInService checkIns;
    private final DaytimeSleepService daytimeSleeps;
    private final BoopTerheles terheles;
    private final ZoneId zone;

    NightEveningReader(LoggedSessionReadPort sessions, RunSessionLogRepository runs, WearableWorkoutRepository workouts,
                       WorkoutReconciler reconciler,
                       HealthSampleRepository samples, FuelDayService fuelDays, WaterLogRepository water,
                       DayMarkerService markers, CheckInService checkIns, DaytimeSleepService daytimeSleeps,
                       BoopProperties props, WearableProperties wearableProperties) {
        this.sessions = sessions;
        this.runs = runs;
        this.workouts = workouts;
        this.reconciler = reconciler;
        this.samples = samples;
        this.fuelDays = fuelDays;
        this.water = water;
        this.markers = markers;
        this.checkIns = checkIns;
        this.daytimeSleeps = daytimeSleeps;
        this.terheles = new BoopTerheles(props);
        this.zone = ZoneId.of(wearableProperties.zone());
    }

    /** {@code nights}: his nights of the last weeks; {@code day}: the day he woke on. Empty without a bedtime. */
    Optional<NightEvening> read(UUID owner, List<Night> nights, Night night, BoopDay day) {
        LocalDateTime bed = bed(night);
        if (bed == null) {
            return Optional.empty();
        }
        LocalDate wake = night.date();
        LocalDate eve = bed.getHour() < 12 ? bed.toLocalDate().minusDays(1) : bed.toLocalDate();
        List<Night> before = nights.stream()
            .filter(n -> n.date().isBefore(wake) && !n.date().isBefore(wake.minusDays(USUAL_DAYS)) && bed(n) != null).toList();
        Map<String, Integer> marked = new HashMap<>();
        for (DayMarkerResponse m : markers.list(owner, eve, eve).getItems()) {
            marked.put(m.getKind(), m.getCount());
        }
        CheckInResponse evening = checkIns.listForDay(owner, eve).stream()
            .filter(c -> c.getStress() != null && LocalTime.parse(c.getSlotTime()).getHour() >= 17)
            .max(Comparator.comparing(CheckInResponse::getSlotTime)).orElse(null);
        Moved moved = moved(owner, eve, wake);
        return Optional.of(NightEvening.of(new Inputs(bed, usualBed(before), naps(owner, eve), activities(moved),
            terheles.yesterdayPercent(day), eaten(owner, eve, wake, bed), water(owner, eve, wake, bed), marked.get("CAFFEINE"),
            marked.get("ALCOHOL"), evening == null ? null : evening.getStress(),
            evening == null ? null : LocalTime.parse(evening.getSlotTime()), pulse(owner, bed), usualPulse(owner, before),
            untimedSession(owner, eve, moved))));
    }

    private List<Nap> naps(UUID owner, LocalDate eve) {
        return daytimeSleeps.between(owner, eve, eve).stream()
            .map(s -> new Nap(s.title(), s.date().atTime(s.start()), s.date().atTime(s.end()), s.asleepMin())).toList();
    }

    /**
     * He lay down before he woke: on the night's own date when the clock allows it, else the evening before. Without a
     * wake time an evening bedtime belongs to the day before.
     */
    static LocalDateTime bed(Night n) {
        if (n.bedtime() == null) {
            return null;
        }
        LocalTime t = clock(n.bedtime());
        if (t == null) {
            return null;
        }
        LocalTime wake = clock(n.wakeup());
        boolean sameDay = wake == null ? t.getHour() < 12 : t.isBefore(wake);
        return (sameDay ? n.date() : n.date().minusDays(1)).atTime(t);
    }

    /** An unreadable clock time is no time. */
    private static LocalTime clock(String s) {
        try {
            return s == null ? null : LocalTime.parse(s);
        } catch (DateTimeParseException e) {
            return null;
        }
    }

    private static LocalTime usualBed(List<Night> before) {
        if (before.size() < USUAL_BEDS) {
            return null;
        }
        double noon = NightEvening.median(before.stream()
            .map(n -> (double) NightEvening.afterNoon(LocalTime.parse(n.bedtime()))).toList());
        return LocalTime.NOON.plusMinutes(Math.round(noon));
    }

    /**
     * What he logged on the two days, what his devices recorded, and which recording belongs to which logged session
     * ({@code copies} by the session's id, {@code matched} every recording that is one).
     */
    private record Moved(Map<LocalDate, List<LoggedSession>> logged, List<WearableWorkoutEntity> recorded,
                         Map<UUID, WearableWorkoutEntity> copies, Set<WearableWorkoutEntity> matched) {}

    private Moved moved(UUID owner, LocalDate eve, LocalDate wake) {
        Map<LocalDate, List<LoggedSession>> logged = sessions.loggedSessionsByDay(owner, eve, wake, zone);
        List<LoggedSession> all = logged.values().stream().flatMap(List::stream).toList();
        List<WearableWorkoutEntity> recorded = WorkoutOverlap
            .distinct(workouts.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(owner, eve, wake)).stream()
            .filter(w -> !w.getEndAt().isBefore(w.getStartAt().plusSeconds(MIN_WORKOUT_MIN * 60L))).toList();
        Map<UUID, WearableWorkoutEntity> copies = new HashMap<>();
        Set<WearableWorkoutEntity> matched = new HashSet<>();
        for (WearableWorkoutEntity w : recorded) {
            reconciler.match(new WorkoutReconciler.HealthWorkout(w.getActivityType(), w.getStartAt(), w.getEndAt(),
                w.getKcal(), w.getAvgHr()), all).ifPresent(l -> {
                    copies.putIfAbsent(l.id(), w);
                    matched.add(w);
                });
        }
        return new Moved(logged, recorded, copies, matched);
    }

    /** Without a clock time a session cannot be placed in the evening; the day's load still counts it. */
    private static boolean placed(LoggedSession l, WearableWorkoutEntity copy) {
        return copy != null || l.start() != null && l.end() != null;
    }

    /** One he logged for the evening's day that stands nowhere on the clock; a run log never has a clock time. */
    private boolean untimedSession(UUID owner, LocalDate eve, Moved m) {
        return m.logged().getOrDefault(eve, List.of()).stream().anyMatch(l -> !placed(l, m.copies().get(l.id())))
            || m.recorded().stream().noneMatch(w -> SportWorkoutKinds.fitsSport(w.getActivityType(), SportWorkoutKinds.RUNNING))
                && !runs.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, eve, eve).isEmpty();
    }

    /** His logged sessions, each with the pulse of the recorded workout it matches, and the recorded ones he did not log. */
    private List<Activity> activities(Moved m) {
        List<Activity> out = new ArrayList<>();
        for (LoggedSession l : m.logged().values().stream().flatMap(List::stream).toList()) {
            WearableWorkoutEntity copy = m.copies().get(l.id());
            if (!placed(l, copy)) {
                continue;
            }
            Instant start = l.start() != null ? l.start() : copy.getStartAt();
            Instant end = l.end() != null ? l.end() : copy.getEndAt();
            boolean gym = l.kind() == LoggedSession.Kind.GYM;
            out.add(new Activity(gym ? "edzés" : SportKindNames.of(l.sport()), local(start), local(end), l.rpe(),
                copy == null ? null : copy.getAvgHr(), gym, !gym && SportWorkoutKinds.isWalk(l.sport())));
        }
        for (WearableWorkoutEntity w : m.recorded()) {
            if (!m.matched().contains(w)) {
                boolean gym = SportWorkoutKinds.isGym(w.getActivityType());
                String sport = SportWorkoutKinds.sportOf(w.getActivityType()); // the phone's own names: „cycling", „soccer"
                String name = gym ? "edzés" : sport != null ? SportKindNames.of(sport)
                    : SportKindNames.isKnown(w.getActivityType()) ? SportKindNames.of(w.getActivityType()) : "mozgás";
                out.add(new Activity(name, local(w.getStartAt()), local(w.getEndAt()), null, w.getAvgHr(), gym,
                    SportWorkoutKinds.isWalk(w.getActivityType())));
            }
        }
        return out;
    }

    /** Up to the bedtime: breakfast on the wake day is not the evening's. */
    private List<Eaten> eaten(UUID owner, LocalDate eve, LocalDate wake, LocalDateTime bed) {
        return Stream.of(eve, wake).flatMap(d -> meals(owner, d).stream()).filter(m -> m.getLoggedAt() != null)
            .map(m -> new Eaten(m.getTitle() == null || m.getTitle().isBlank() ? "étkezés" : m.getTitle(),
                local(m.getLoggedAt().toInstant()), m.getMacros() == null ? 0 : (int) Math.round(num(m.getMacros().getKcal())),
                m.getMacros() == null ? 0 : num(m.getMacros().getF()),
                m.getNutrients() == null ? 0 : num(m.getNutrients().getSugarG()), "drink".equals(m.getSlot())))
            .filter(e -> !e.at().isAfter(bed)).toList();
    }

    private List<MealResponse> meals(UUID owner, LocalDate day) {
        List<MealResponse> m = fuelDays.getDay(owner, day).getMeals();
        return m == null ? List.of() : m;
    }

    private List<Water> water(UUID owner, LocalDate eve, LocalDate wake, LocalDateTime bed) {
        return Stream.of(eve, wake)
            .flatMap(d -> water.findByCreatedByAndLogDateAndDeletedFalseOrderByCreatedAtAsc(owner, d).stream())
            .map(w -> new Water(local(w.getCreatedAt()), w.getAmountMl())).filter(w -> !w.at().isAfter(bed)).toList();
    }

    private List<Pulse> pulse(UUID owner, LocalDateTime bed) {
        return samples.findWindow(owner, HEART_RATE, bed.minusMinutes(NightEvening.PULSE_WINDOW_MIN).atZone(zone).toInstant(),
                bed.atZone(zone).toInstant()).stream()
            .filter(s -> s.getValue() != null).map(s -> new Pulse(local(s.getStartAt()), s.getValue())).toList();
    }

    /** The middle value of the same hours of his earlier evenings: one workout there does not move it. */
    private Integer usualPulse(UUID owner, List<Night> before) {
        List<List<Pulse>> evenings = before.stream().map(n -> pulse(owner, bed(n)))
            .filter(p -> p.size() >= EVENING_READINGS).toList();
        return evenings.size() < USUAL_EVENINGS ? null
            : (int) Math.round(NightEvening.median(evenings.stream().flatMap(List::stream).map(Pulse::bpm).toList()));
    }

    private LocalDateTime local(Instant at) {
        return at.atZone(zone).toLocalDateTime();
    }

    private static double num(BigDecimal v) {
        return v == null ? 0 : v.doubleValue();
    }
}
