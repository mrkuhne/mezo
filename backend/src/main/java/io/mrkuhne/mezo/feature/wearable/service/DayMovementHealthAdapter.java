package io.mrkuhne.mezo.feature.wearable.service;

import io.mrkuhne.mezo.feature.train.service.DayMovementHealthPort;
import io.mrkuhne.mezo.feature.train.service.HealthWorkoutView;
import io.mrkuhne.mezo.feature.train.service.LoggedSession;
import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.feature.wearable.repository.WearableWorkoutRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Train's {@link DayMovementHealthPort} (mezo-r36n9.326). Each Health row goes through the same
 * {@link WorkoutReconciler} as {@link WatchWorkoutEnergyAdapter}; for one logged session the largest kcal wins (ties:
 * earlier start), so a block's kcal equals the ceremony's. An unmatched row overlapping a logged session is a
 * duplicate or an incidental walk and is dropped; among overlapping unmatched rows the largest kcal stays.
 */
@Component
@RequiredArgsConstructor
public class DayMovementHealthAdapter implements DayMovementHealthPort {

    private static final Comparator<HealthWorkoutView> BEST = Comparator
        .comparing((HealthWorkoutView v) -> v.kcal() == null ? -1 : v.kcal())
        .thenComparing(HealthWorkoutView::start, Comparator.nullsLast(Comparator.reverseOrder()));

    private final WearableWorkoutRepository workouts;
    private final WorkoutReconciler reconciler;

    @Override
    public DayHealth day(UUID userId, LocalDate date, List<LoggedSession> logged) {
        Map<UUID, HealthWorkoutView> matched = new HashMap<>();
        List<HealthWorkoutView> unmatched = new ArrayList<>();
        for (WearableWorkoutEntity w : workouts.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(userId, date, date)) {
            HealthWorkoutView view = view(w);
            Optional<LoggedSession> match = reconciler.match(new WorkoutReconciler.HealthWorkout(w.getActivityType(),
                w.getStartAt(), w.getEndAt(), w.getKcal(), w.getAvgHr()), logged);
            if (match.isPresent()) {
                matched.merge(match.get().id(), view, (a, b) -> BEST.compare(a, b) >= 0 ? a : b);
            } else if (logged.stream().noneMatch(l -> overlaps(view, l.start(), l.end()))) {
                unmatched.add(view);
            }
        }
        List<HealthWorkoutView> standalone = new ArrayList<>();
        unmatched.stream().sorted(BEST.reversed()).forEach(v -> {
            if (standalone.stream().noneMatch(s -> overlaps(v, s.start(), s.end()))) {
                standalone.add(v);
            }
        });
        standalone.sort(Comparator.comparing(HealthWorkoutView::start, Comparator.nullsLast(Comparator.naturalOrder())));
        return new DayHealth(matched, standalone);
    }

    @Override
    public Set<LocalDate> workoutDates(UUID userId, LocalDate from, LocalDate to) {
        Set<LocalDate> dates = new TreeSet<>();
        workouts.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(userId, from, to)
            .forEach(w -> dates.add(w.getDate()));
        return dates;
    }

    private static boolean overlaps(HealthWorkoutView v, Instant start, Instant end) {
        return v.start() != null && v.end() != null && start != null && end != null
            && v.start().isBefore(end) && start.isBefore(v.end());
    }

    private static HealthWorkoutView view(WearableWorkoutEntity w) {
        return new HealthWorkoutView(w.getId(), w.getActivityType(), w.getStartAt(), w.getEndAt(), w.getKcal(),
            w.getAvgHr(), w.getMaxHr(), w.getDistanceM(), device(w.getSourceName()));
    }

    static HealthWorkoutView.Device device(String sourceName) {
        String s = sourceName == null ? "" : sourceName.toLowerCase(Locale.ROOT);
        if (s.contains("huawei")) {
            return HealthWorkoutView.Device.HUAWEI;
        }
        return s.contains("apple watch") ? HealthWorkoutView.Device.APPLE_WATCH : HealthWorkoutView.Device.OTHER;
    }
}
