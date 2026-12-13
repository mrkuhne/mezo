package io.mrkuhne.mezo.feature.atlas.living.service;

import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.core.stats.AtlasStats;
import io.mrkuhne.mezo.feature.atlas.core.stats.Baseline;
import io.mrkuhne.mezo.feature.atlas.living.config.LivingProperties;
import io.mrkuhne.mezo.feature.biometrics.checkin.config.CheckInPlanProperties;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.boop.config.BoopProperties;
import io.mrkuhne.mezo.feature.boop.service.BoopDay;
import io.mrkuhne.mezo.feature.boop.service.BoopDayAssembler;
import io.mrkuhne.mezo.feature.boop.service.BoopScores;
import io.mrkuhne.mezo.feature.capacity.config.CapacityProperties;
import io.mrkuhne.mezo.feature.capacity.service.CapacityDay;
import io.mrkuhne.mezo.feature.capacity.service.CapacityDayService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import java.util.function.Supplier;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * Reads the inputs of the living state (mezo-r36n9.420 W2) from the existing services, never writing and never
 * starting a model call: the load verdict comes from {@code CapacityDayService#history}, which only uses stored or
 * rule scores. Each source is read on its own and guarded — one that fails or is switched off by the owner becomes an
 * absent input, so the state call itself never fails because of a source. Deliberately not transactional: the
 * services it calls open their own transactions, and a failed read must not poison the rest.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_LIVING_SWITCH, havingValue = "true")
public class LivingInputReader {

    private static final String STATE_DONE = "done";
    private static final String STATUS_ACTIVE = "active";
    private static final LocalTime END_OF_DAY = LocalTime.of(23, 59);

    private final OwnerToday ownerToday;
    private final AtlasDataUseService dataUse;
    private final AtlasLanguage language;
    private final BoopDayAssembler dayAssembler;
    private final BoopProperties boopProperties;
    private final CapacityDayService capacity;
    private final CapacityProperties capacityProperties;
    private final WorkoutWindowQueryService windowQuery;
    private final WorkoutSessionRepository workoutSessions;
    private final CheckInRepository checkIns;
    private final CheckInPlanProperties checkInPlan;
    private final HabitDayRepository habitDays;
    private final LivingProperties properties;

    /** The owner's calendar day; a future {@code date} is a 400, {@code null} means today. */
    public LocalDate requireDate(LocalDate date) {
        LocalDate today = ownerToday.today();
        if (date != null && date.isAfter(today)) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("VALIDATION_INVALID_VALUE", "date").build(), HttpStatus.BAD_REQUEST);
        }
        return date == null ? today : date;
    }

    public LivingInputs read(UUID owner, LocalDate date) {
        ZoneId zone = ownerToday.zone();
        Instant now = ownerToday.now();
        boolean today = date.equals(ownerToday.today());
        LocalTime localNow = today ? LocalTime.ofInstant(now, zone).withSecond(0).withNano(0) : END_OF_DAY;
        Map<String, Boolean> use = dataUse.all(owner);
        Set<String> withheld = new HashSet<>();
        use.forEach((domain, allowed) -> {
            if (!allowed) {
                withheld.add(domain);
            }
        });

        BoopDay day = guarded("boop day", () -> dayAssembler.assemble(owner, date), null);
        BoopScores.Scores scores = null;
        // Readiness is derived from sleep as well as recovery data: with either switched off it counts as missing.
        if (day != null && !withheld.contains("recovery") && !withheld.contains("sleep")) {
            final BoopDay assembled = day;
            scores = guarded("boop scores", () -> new BoopScores(boopProperties).compute(assembled, localNow), null);
        }

        String verdict = null;
        boolean calendarKnown = false;
        if (capacityProperties.enabled() && !withheld.contains("training")) {
            CapacityDay capacityDay = guarded("capacity day", () -> capacity.history(owner, date, date).get(0).day(), null);
            if (capacityDay != null) {
                verdict = capacityDay.verdict();
                calendarKnown = capacityDay.calendarKnown();
            }
        }

        List<WorkoutWindowQueryService.Window> windows = null;
        boolean live = false;
        if (!withheld.contains("training")) {
            windows = guarded("workout windows", () -> windowQuery.windowsFor(owner, date), null);
            if (today) {
                live = guarded("live workout", () -> workoutSessions.findByCreatedByAndDateOrderByCreatedAtAsc(owner, date)
                    .stream().anyMatch(s -> STATUS_ACTIVE.equals(s.getStatus())), false);
            }
        }

        LivingInputs.Checkins checkinInput = new LivingInputs.Checkins(false, List.of(), Set.of());
        LivingInputs.Energy energy = new LivingInputs.Energy(null, null, null, null, 0);
        if (!withheld.contains("mood")) {
            List<CheckInEntity> rows = guarded("check-ins", () -> checkIns.findByCreatedByAndDeletedFalseAndDateBetween(
                owner, date.minusDays(properties.energy().baselineDays()), date), List.of());
            checkinInput = checkins(rows, date);
            energy = energy(rows, date);
        }

        LivingInputs.HabitCount habits = new LivingInputs.HabitCount(false, 0, 0);
        if (!withheld.contains("habits")) {
            List<HabitDayEntity> rows = guarded("habit rows", () -> habitDays.findByCreatedByAndHabitDate(owner, date), List.of());
            habits = new LivingInputs.HabitCount(true, rows.size(),
                (int) rows.stream().filter(r -> HabitDayEntity.STATUS_DONE.equals(r.getStatus())).count());
        }

        return new LivingInputs(owner, date, today, now, zone, localNow, language.of(owner), Set.copyOf(withheld), day,
            scores, verdict, calendarKnown, windows, live, checkinInput, energy, habits);
    }

    private LivingInputs.Checkins checkins(List<CheckInEntity> rows, LocalDate date) {
        List<LocalTime> slots = checkInPlan.slots().keySet().stream().sorted().map(LocalTime::parse).toList();
        Set<LocalTime> done = new HashSet<>();
        for (CheckInEntity row : rows) {
            if (date.equals(row.getDate()) && STATE_DONE.equals(row.getState())) {
                done.add(LocalTime.parse(row.getSlotTime()));
            }
        }
        return new LivingInputs.Checkins(true, slots, done);
    }

    /** The day's latest answered energy and the mean / sd of the daily means of the days before it. */
    private LivingInputs.Energy energy(List<CheckInEntity> rows, LocalDate date) {
        List<CheckInEntity> answered = rows.stream()
            .filter(r -> STATE_DONE.equals(r.getState()) && r.getEnergy() != null).toList();
        CheckInEntity latest = answered.stream().filter(r -> date.equals(r.getDate()))
            .max(Comparator.comparing(CheckInEntity::getSlotTime)).orElse(null);
        Map<LocalDate, List<Integer>> perDay = new HashMap<>();
        answered.stream().filter(r -> r.getDate().isBefore(date))
            .forEach(r -> perDay.computeIfAbsent(r.getDate(), d -> new ArrayList<>()).add(r.getEnergy()));
        Map<LocalDate, Double> series = new TreeMap<>();
        perDay.forEach((d, values) -> series.put(d, values.stream().mapToInt(Integer::intValue).average().orElse(0)));
        Baseline baseline = AtlasStats.baseline(series, date, properties.energy().baselineDays());
        return new LivingInputs.Energy(latest == null ? null : latest.getEnergy(), latest == null ? null : latest.getId(),
            baseline.mean().isPresent() ? baseline.mean().getAsDouble() : null,
            baseline.sd().isPresent() ? baseline.sd().getAsDouble() : null, baseline.n());
    }

    private <T> T guarded(String what, Supplier<T> read, T fallback) {
        try {
            return read.get();
        } catch (RuntimeException e) {
            log.warn("Atlas living: {} could not be read, the state goes without it: {}", what, e.toString());
            return fallback;
        }
    }
}
