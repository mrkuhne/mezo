package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/**
 * Read-only view of the owner's logged gym and sport sessions (Boop B1, mezo-r36n9.11). The one
 * door the {@code wearable} slice uses into train — train never imports wearable, so no cycle.
 * Runs are not exposed: {@code run_session_log} has a date and a duration but no clock time, so
 * nothing could match a Health workout against it.
 *
 * <p>A gym instance's end is {@code finished_at}; when that is null (auto-closed → untrustworthy)
 * it falls back to {@code started_at + active_seconds}, then {@code started_at + duration_est},
 * else the end stays null (start-only match).
 */
@Service
@RequiredArgsConstructor
public class LoggedSessionReadPort {

    private static final int SECONDS_PER_MINUTE = 60;
    private static final double MIN_GYM_RPE = 5;
    private static final double MAX_RPE = 10;

    private final WorkoutSessionRepository workoutSessions;
    private final SportSessionRepository sportSessions;
    private final ExerciseSetRepository sets;

    /** Completed gym instances and sport sessions dated in {@code [from, to]}; clock times read in {@code zone}. */
    public List<LoggedSession> loggedSessions(UUID user, LocalDate from, LocalDate to, ZoneId zone) {
        List<LoggedSession> out = new ArrayList<>();
        List<WorkoutSessionEntity> gyms = workoutSessions.findDoneInstancesBetween(user, from, to);
        Map<UUID, Double> rpe = gymRpe(user, gyms);
        for (WorkoutSessionEntity w : gyms) {
            out.add(gym(w).withRpe(rpe.get(w.getId())));
        }
        for (SportSessionEntity s : sportSessions.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(
                user, from, to)) {
            out.add(sport(s, zone));
        }
        return List.copyOf(out);
    }

    /**
     * Gym effort per instance: {@code 10 − mean RIR} of its working sets that carry a RIR, clamped
     * {@value #MIN_GYM_RPE}–{@value #MAX_RPE}; an instance without any RIR has no entry. One read for all instances.
     */
    private Map<UUID, Double> gymRpe(UUID user, List<WorkoutSessionEntity> gyms) {
        if (gyms.isEmpty()) {
            return Map.of();
        }
        return sets.findWorkingSetsInSessions(user, gyms.stream().map(WorkoutSessionEntity::getId).toList())
            .stream()
            .filter(s -> s.getRir() != null)
            .collect(Collectors.groupingBy(ExerciseSetEntity::getWorkoutSessionId,
                Collectors.averagingInt(ExerciseSetEntity::getRir)))
            .entrySet().stream()
            .collect(Collectors.toMap(Map.Entry::getKey,
                e -> Math.max(MIN_GYM_RPE, Math.min(MAX_RPE, MAX_RPE - e.getValue()))));
    }

    /** One gym instance flattened — also the session {@link WorkoutEnergyService} asks the watch about. */
    static LoggedSession gym(WorkoutSessionEntity w) {
        Instant start = w.getStartedAt();
        Instant end = null;
        if (start != null) {
            if (w.getFinishedAt() != null && w.getFinishedAt().isAfter(start)) {
                end = w.getFinishedAt();
            } else if (w.getActiveSeconds() != null && w.getActiveSeconds() > 0) {
                end = start.plusSeconds(w.getActiveSeconds());
            } else if (w.getDurationEst() != null && w.getDurationEst() > 0) {
                end = start.plus(Duration.ofMinutes(w.getDurationEst()));
            }
        }
        int minutes = end != null ? (int) Duration.between(start, end).toMinutes()
            : w.getDurationEst() != null ? w.getDurationEst() : 0;
        return new LoggedSession(LoggedSession.Kind.GYM, w.getId(), null, start, end, minutes, null);
    }

    private static LoggedSession sport(SportSessionEntity s, ZoneId zone) {
        Instant start = null;
        if (s.getTime() != null && !s.getTime().isBlank()) {
            try {
                start = s.getDate().atTime(LocalTime.parse(s.getTime())).atZone(zone).toInstant();
            } catch (DateTimeParseException e) {
                start = null; // an unreadable clock time is no time
            }
        }
        int minutes = s.getDurationMin() == null ? 0 : s.getDurationMin();
        Instant end = start != null && minutes > 0 ? start.plus(Duration.ofMinutes(minutes)) : null;
        Double rpe = s.getRpe() == null ? null : Math.max(1, Math.min(MAX_RPE, s.getRpe().doubleValue()));
        return new LoggedSession(LoggedSession.Kind.SPORT, s.getId(), s.getSport(), start, end, minutes, s.getKcal(),
            rpe);
    }
}
