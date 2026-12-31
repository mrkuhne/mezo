package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * The rows that are one exercise (mezo-r36n9.593). In a block that alternates two weeks a workout can stand on several
 * days: those days carry the same {@code workout_key} and always hold the same exercises in the same order, one row per
 * day. Whoever changes one of the rows changes them all. A day without a key is only itself.
 */
final class WorkoutCopies {

    private record Place(UUID workoutKey, int orderIndex, String identity) {}

    private final Map<UUID, List<ExerciseEntity>> byRow = new HashMap<>();

    private WorkoutCopies() {}

    /** {@code days}: the template days, {@code rows}: their exercises, both in day then list order. */
    static WorkoutCopies of(List<WorkoutSessionEntity> days, List<ExerciseEntity> rows) {
        Map<UUID, UUID> keyOfDay = new HashMap<>();
        days.stream().filter(d -> d.getWorkoutKey() != null).forEach(d -> keyOfDay.put(d.getId(), d.getWorkoutKey()));
        Map<Place, List<ExerciseEntity>> byPlace = new LinkedHashMap<>();
        WorkoutCopies copies = new WorkoutCopies();
        for (ExerciseEntity e : rows) {
            UUID key = keyOfDay.get(e.getWorkoutSessionId());
            List<ExerciseEntity> same = key == null ? new ArrayList<>() : byPlace.computeIfAbsent(
                new Place(key, e.getOrderIndex() == null ? 0 : e.getOrderIndex(), ExerciseHistoryResolver.identityKey(e)),
                k -> new ArrayList<>());
            same.add(e);
            copies.byRow.put(e.getId(), same);
        }
        return copies;
    }

    /** Every row of the exercise, {@code e} included. */
    List<ExerciseEntity> all(ExerciseEntity e) {
        return byRow.getOrDefault(e.getId(), List.of(e));
    }

    /** {@code e} is the first of its rows: the one that stands for the exercise in a list. */
    boolean first(ExerciseEntity e) {
        return all(e).get(0).getId().equals(e.getId());
    }
}
