package io.mrkuhne.mezo.feature.train.service;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Optional;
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

    /** Heart-rate buckets starting inside {@code [from, to]}, oldest first (S3, the heart section). */
    List<HeartPoint> heartRate(UUID userId, Instant from, Instant to);

    /** The first one-minute heart-rate recovery the watch recorded from 5 minutes before to 60 after the end. */
    Optional<Integer> recoveryOneMinute(UUID userId, Instant end);

    /** One heart-rate bucket: its span and its bpm. */
    record HeartPoint(Instant at, Instant until, int bpm) {}

    record DayHealth(Map<UUID, HealthWorkoutView> matched, List<HealthWorkoutView> standalone) {}
}
