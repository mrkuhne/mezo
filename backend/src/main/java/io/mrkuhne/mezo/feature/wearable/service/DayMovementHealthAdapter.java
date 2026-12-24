package io.mrkuhne.mezo.feature.wearable.service;

import io.mrkuhne.mezo.feature.train.service.DayMovementHealthPort;
import io.mrkuhne.mezo.feature.train.service.HealthWorkoutView;
import io.mrkuhne.mezo.feature.train.service.LoggedSession;
import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.feature.wearable.entity.HealthSampleEntity;
import io.mrkuhne.mezo.feature.wearable.repository.HealthSampleRepository;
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
    private final HealthSampleRepository samples;

    @Override
    public DayHealth day(UUID userId, LocalDate date, List<LoggedSession> logged) {
        Map<UUID, HealthWorkoutView> matched = new HashMap<>();
        List<HealthWorkoutView> unmatched = new ArrayList<>();
        for (WearableWorkoutEntity w : WorkoutOverlap.distinct(
                workouts.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(userId, date, date))) {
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

    @Override
    public List<HeartPoint> heartRate(UUID userId, Instant from, Instant to) {
        List<HeartPoint> out = new ArrayList<>();
        // A bucket that began up to one bucket before the start still overlaps the window.
        for (HealthSampleEntity e : samples.findWindow(userId, "heart_rate", from.minusSeconds(BUCKET_SECONDS), to)) {
            if (e.getValue() == null || e.getValue() <= 0) {
                continue;
            }
            // A sample without its own span is a five-minute bucket (the sync's bucket size).
            Instant until = e.getEndAt() != null && e.getEndAt().isAfter(e.getStartAt())
                ? e.getEndAt() : e.getStartAt().plusSeconds(BUCKET_SECONDS);
            if (until.isAfter(from) && e.getStartAt().isBefore(to)) {
                out.add(new HeartPoint(e.getStartAt(), until, (int) Math.round(e.getValue())));
            }
        }
        return out;
    }

    @Override
    public Optional<Integer> recoveryOneMinute(UUID userId, Instant end) {
        return samples.findWindow(userId, "hr_recovery_1min", end.minusSeconds(300), end.plusSeconds(3600)).stream()
            .filter(e -> e.getValue() != null && e.getValue() > 0)
            .findFirst()
            .map(e -> (int) Math.round(e.getValue()));
    }

    private static final long BUCKET_SECONDS = 300;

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
