package io.mrkuhne.mezo.feature.wearable.service;

import java.util.Collection;
import java.util.Objects;

/**
 * A day's burned (active) energy. Apple Health's day total is the first source, but some watch apps (Huawei Health)
 * write only each workout's energy and no day samples, so the day's workouts fill in; when both exist the larger
 * wins, since the day total already holds the workouts (mezo-r36n9.325).
 */
public final class BurnedEnergy {

    private BurnedEnergy() {
    }

    /** {@code null} only when neither the day total nor any workout knows a number. */
    public static Integer of(Integer dayActiveKcal, Collection<Integer> workoutKcals) {
        Integer workouts = workoutKcals.stream().filter(Objects::nonNull).reduce(Integer::sum).orElse(null);
        if (dayActiveKcal == null) {
            return workouts;
        }
        return workouts == null ? dayActiveKcal : Math.max(dayActiveKcal, workouts);
    }
}
