package io.mrkuhne.mezo.feature.train.service;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Consumer-owned port (the {@link WatchWorkoutEnergyPort} pattern, mezo-r36n9.326): the day's Health workouts for the
 * „Aznapi mozgás” read, de-duplicated — each logged session keeps at most one Health workout (the largest kcal, the
 * energy adapter's pick), an unmatched one overlapping a logged session is dropped, the rest stand alone.
 */
public interface DayMovementHealthPort {

    DayHealth day(UUID userId, LocalDate date, List<LoggedSession> logged);

    /** The dates in the range that hold any live Health workout. */
    Set<LocalDate> workoutDates(UUID userId, LocalDate from, LocalDate to);

    record DayHealth(Map<UUID, HealthWorkoutView> matched, List<HealthWorkoutView> standalone) {}
}
