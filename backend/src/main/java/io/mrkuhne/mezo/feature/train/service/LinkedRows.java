package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Every row of one exercise of a block, for whoever writes it (mezo-r36n9.593): in a block that alternates two weeks a
 * workout stands on several days and stays the same on all of them ({@link WorkoutCopies}). In a one-week block, and for
 * a row of a done or running workout, only the row itself.
 */
@Component
@RequiredArgsConstructor
class LinkedRows {

    private final WorkoutSessionRepository sessions;
    private final ExerciseRepository exercises;

    /** {@code e} first, then its other rows. */
    List<ExerciseEntity> of(ExerciseEntity e) {
        UUID owner = e.getCreatedBy();
        WorkoutSessionEntity day = sessions.findById(e.getWorkoutSessionId()).orElse(null);
        if (day == null || day.getWorkoutKey() == null || day.getTemplateSessionId() != null) {
            return List.of(e);
        }
        List<ExerciseEntity> others = copies(owner, days(owner, day)).all(e).stream()
            .filter(c -> !c.getId().equals(e.getId())).toList();
        return Stream.concat(Stream.of(e), others.stream()).toList();
    }

    /** The rows of every exercise on {@code days} (one workout's days, {@link #days}), read once for all of them. */
    WorkoutCopies copies(UUID owner, List<WorkoutSessionEntity> days) {
        return WorkoutCopies.of(days, exercises.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(owner,
            days.stream().map(WorkoutSessionEntity::getId).toList()));
    }

    /** The days the workout of {@code day} stands on, {@code day} included; only {@code day} without a key. */
    List<WorkoutSessionEntity> days(UUID owner, WorkoutSessionEntity day) {
        if (day.getWorkoutKey() == null || day.getTemplateSessionId() != null || day.getMesocycleId() == null) {
            return List.of(day);
        }
        return sessions.findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(owner, List.of(day.getMesocycleId())).stream()
            .filter(d -> d.getTemplateSessionId() == null && day.getWorkoutKey().equals(d.getWorkoutKey())).toList();
    }
}
