package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.boop.entity.WorkoutTimeOverrideEntity;
import io.mrkuhne.mezo.feature.boop.repository.WorkoutTimeOverrideRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.SportScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.repository.SportScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService.PlannedSession;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.SportKindNames;
import io.mrkuhne.mezo.feature.train.service.SportSlotSkipService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService.PlannedRun;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The day's plan as facts (mezo-r36n9.585): the gym session with everything the owner changed on it, the weekly sport
 * slots and the prescribed runs, without what was skipped. It lives here because the moved start time does
 * ({@link SessionTimeService} writes it). A past day is told only by a plan that already existed that day: the timetable keeps no
 * history, and yesterday's plan must not be rewritten by today's edit.
 */
@Service
@RequiredArgsConstructor
public class PlannedSessionFactReader implements FactReader {

    private final EffectivePlanService effectivePlan;
    private final WorkoutTimeOverrideRepository movedTimes;
    private final SportScheduleSlotRepository sportSlots;
    private final SportSlotSkipService sportSkips;
    private final WorkoutWindowQueryService workoutWindows;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.PLANNED_SESSION;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<LifeFact> facts = new ArrayList<>();
        Map<LocalDate, LocalTime> moved = movedTimes.findByCreatedByAndDateBetween(user, from, to).stream()
            .collect(Collectors.toMap(WorkoutTimeOverrideEntity::getDate, WorkoutTimeOverrideEntity::getTime));
        effectivePlan.plannedSessions(user, from, to).forEach((day, session) -> {
            if (existed(session.template().getCreatedAt(), day)) {
                facts.add(gym(day, session, Optional.ofNullable(moved.get(day))));
            }
        });
        addSport(facts, user, from, to);
        for (Map.Entry<LocalDate, List<PlannedRun>> e : workoutWindows.plannedRuns(user, from, to).entrySet()) {
            e.getValue().stream().filter(r -> existed(r.plannedAt(), e.getKey())).map(r -> run(e.getKey(), r))
                .forEach(facts::add);
        }
        facts.sort(Comparator.comparing(LifeFact::day)
            .thenComparing(LifeFact::at, Comparator.nullsLast(Comparator.naturalOrder()))
            .thenComparing(LifeFact::sourceId));
        return List.copyOf(facts);
    }

    private boolean existed(Instant plannedAt, LocalDate day) {
        return plannedAt == null || !ownerClock.dayOf(plannedAt).isAfter(day);
    }

    private static LifeFact gym(LocalDate day, PlannedSession session, Optional<LocalTime> movedTo) {
        String label = session.label() == null || session.label().isBlank() ? "" : ", " + session.label().strip();
        return planned(session.template().getId(), day)
            .at(session.time(movedTo))
            .headline("Terv: edzés" + label + (session.minutes() == null ? "" : ", " + session.minutes() + " perc"))
            .detail(session.exercises().stream().map(e -> line(session, e)).collect(Collectors.joining(", ")))
            .measure(Measure.DURATION_MIN, session.minutes())
            .recordedAt(session.template().getCreatedAt())
            .build();
    }

    private static String line(PlannedSession session, ExerciseEntity e) {
        return e.getName() + " " + session.sets(e) + " sorozat"
            + (e.getRepMin() == null || e.getRepMax() == null ? "" : ", " + e.getRepMin() + "–" + e.getRepMax()
                + " ismétlés");
    }

    private void addSport(List<LifeFact> facts, UUID user, LocalDate from, LocalDate to) {
        List<SportScheduleSlotEntity> slots = sportSlots.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(user);
        if (slots.isEmpty()) {
            return;
        }
        SportSlotSkipService.SportSkips skips = sportSkips.skipsBetween(user, from, to);
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            int dow = day.getDayOfWeek().getValue() - 1; // 0=Hét..6=Vas (schedule-slot convention)
            for (SportScheduleSlotEntity s : slots) {
                if (s.getDayOfWeek() != null && s.getDayOfWeek() == dow && existed(s.getCreatedAt(), day)
                    && !skips.contains(dow, s.getTime(), day)) {
                    facts.add(sport(day, s));
                }
            }
        }
    }

    private static LifeFact sport(LocalDate day, SportScheduleSlotEntity s) {
        return planned(s.getId(), day)
            .at(HuText.clock(s.getTime()))
            .headline("Terv: " + SportKindNames.of(s.getSport()) + ("match".equals(s.getKind()) ? ", meccs" : "")
                + (s.getDurationMin() == null ? "" : ", " + s.getDurationMin() + " perc"))
            .measure(Measure.DURATION_MIN, s.getDurationMin())
            .recordedAt(s.getCreatedAt())
            .build();
    }

    private static LifeFact run(LocalDate day, PlannedRun run) {
        return planned(run.blockId(), day)
            .at(run.time())
            .headline("Terv: futás" + (run.label() == null || run.label().isBlank() ? "" : ", " + run.label().strip()))
            .recordedAt(run.plannedAt())
            .build();
    }

    private static LifeFact.Builder planned(UUID sourceId, LocalDate day) {
        return LifeFact.of(FactType.PLANNED_SESSION, sourceId, day).status(FactStatus.PLANNED);
    }
}
