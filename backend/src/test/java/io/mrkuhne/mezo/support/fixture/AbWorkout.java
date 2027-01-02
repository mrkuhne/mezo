package io.mrkuhne.mezo.support.fixture;

import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * One workout of a running block of two alternating weeks (mezo-r36n9.593): its days ({@code "A1"} = week A, Monday),
 * all under one key, and the same exercises on each of them.
 */
public class AbWorkout {

    private static final List<String> LABELS = List.of("Hét", "Kedd", "Sze", "Csü", "Pén", "Szo", "Vas");

    /** What the rows are written with. */
    public record Store(UUID owner, TrainPopulator train, WorkoutSessionRepository sessions, ExerciseRepository exercises) {}

    public final UUID key = UUID.randomUUID();
    public final List<WorkoutSessionEntity> days = new ArrayList<>();
    public final List<List<ExerciseEntity>> rows = new ArrayList<>();
    private final Store store;

    /** @param exercises name, muscle, sets — again and again */
    public AbWorkout(Store store, MesocycleEntity run, String places, Object... exercises) {
        this.store = store;
        for (String place : places.split(" ")) {
            int weekday = place.charAt(1) - '1';
            WorkoutSessionEntity day = store.train().createWorkoutSession(store.owner(), run.getId(), LABELS.get(weekday),
                "gym", (place.charAt(0) == 'A' ? 0 : 7) + weekday, "active");
            day.setWeekVariant(place.substring(0, 1));
            day.setWorkoutKey(key);
            days.add(store.sessions().saveAndFlush(day));
            List<ExerciseEntity> of = new ArrayList<>();
            for (int i = 0; i < exercises.length; i += 3) {
                ExerciseEntity e = store.train().createExercise(store.owner(), day.getId(), (String) exercises[i],
                    (String) exercises[i + 1], "compound");
                e.setWorkingSets((Integer) exercises[i + 2]);
                e.setOrderIndex(i / 3);
                of.add(store.train().save(e));
            }
            rows.add(of);
        }
    }

    /** What is stored on its {@code day}-th day now, in list order. */
    public List<ExerciseEntity> on(int day) {
        return store.exercises().findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(store.owner(),
            List.of(days.get(day).getId()));
    }

    /** The sets of its {@code exercise}-th exercise on every day it stands on. */
    public List<Integer> sets(int exercise) {
        return rows.stream().map(r -> store.exercises().findById(r.get(exercise).getId()).orElseThrow()
            .getWorkingSets()).toList();
    }

    /** Every planned set logged on each of its days in {@code week}. */
    public List<WorkoutSessionEntity> done(MesocycleEntity run, int week) {
        return done(run, week, 8);
    }

    public List<WorkoutSessionEntity> done(MesocycleEntity run, int week, int reps) {
        List<WorkoutSessionEntity> out = new ArrayList<>();
        String letter = week % 2 == 1 ? "A" : "B";
        for (int d = 0; d < days.size(); d++) {
            if (!letter.equals(days.get(d).getWeekVariant())) {
                continue;
            }
            LocalDate date = run.getStartDate().plusDays(7L * (week - 1) + days.get(d).getOrderIndex() % 7);
            WorkoutSessionEntity instance = store.train().createWorkoutInstance(store.owner(), days.get(d), date,
                "completed");
            int i = 0;
            for (ExerciseEntity e : rows.get(d)) {
                for (int s = 0; s < store.exercises().findById(e.getId()).orElseThrow().getWorkingSets(); s++) {
                    store.train().createLoggedSet(store.owner(), e.getId(), instance.getId(), i++, "60", reps, 2);
                }
            }
            out.add(instance);
        }
        return out;
    }
}
