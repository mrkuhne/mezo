package io.mrkuhne.mezo.feature.wearable.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.train.service.LoggedSession;
import io.mrkuhne.mezo.feature.train.service.LoggedSessionReadPort;
import io.mrkuhne.mezo.feature.train.service.SportKindNames;
import io.mrkuhne.mezo.feature.train.service.sport.SportWorkoutKinds;
import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.feature.wearable.repository.WearableWorkoutRepository;
import io.mrkuhne.mezo.feature.wearable.service.WorkoutReconciler.HealthWorkout;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.Duration;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The workouts the watch recorded, told as a measurement (mezo-r36n9.585). One that is a session the owner also logged
 * says so and does not count again.
 */
@Service
@RequiredArgsConstructor
public class WatchWorkoutFactReader implements FactReader {

    private static final int METRES_PER_KM = 1000;

    private final WearableWorkoutRepository workouts;
    private final LoggedSessionReadPort logged;
    private final WorkoutReconciler reconciler;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.WATCH_WORKOUT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<WearableWorkoutEntity> rows = WorkoutOverlap.distinct(
            workouts.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(user, from, to));
        if (rows.isEmpty()) {
            return List.of();
        }
        Map<LocalDate, List<LoggedSession>> sessions = logged.loggedSessionsByDay(user, from, to, ownerClock.zone());
        return rows.stream().map(w -> fact(w, isLogged(w, sessions.getOrDefault(w.getDate(), List.of())))).toList();
    }

    private boolean isLogged(WearableWorkoutEntity w, List<LoggedSession> sessions) {
        return reconciler.match(
            new HealthWorkout(w.getActivityType(), w.getStartAt(), w.getEndAt(), w.getKcal(), w.getAvgHr()), sessions)
            .isPresent();
    }

    private LifeFact fact(WearableWorkoutEntity w, boolean sameAsLogged) {
        Long minutes = w.getStartAt() == null || w.getEndAt() == null ? null
            : Duration.between(w.getStartAt(), w.getEndAt()).toMinutes();
        StringBuilder headline = new StringBuilder("Az óra szerint: ").append(kind(w.getActivityType()));
        if (minutes != null) {
            headline.append(", ").append(minutes).append(" perc");
        }
        if (w.getKcal() != null) {
            headline.append(", ").append(w.getKcal()).append(" kcal");
        }
        if (w.getDistanceM() != null && w.getDistanceM() > 0) {
            headline.append(", ").append(HuText.num(w.getDistanceM().doubleValue() / METRES_PER_KM, 1)).append(" km");
        }
        if (w.getAvgHr() != null) {
            headline.append(", átlagpulzus ").append(w.getAvgHr());
        }
        return LifeFact.of(FactType.WATCH_WORKOUT, w.getId(), w.getDate())
            .at(ownerClock.timeOn(w.getDate(), w.getStartAt()))
            .headline(headline.toString())
            .detail(sameAsLogged ? "ugyanaz, mint a naplózott mozgás" : "")
            // the logged one counts: what adds up must not be there twice
            .measure(Measure.DURATION_MIN, sameAsLogged ? null : minutes)
            .measure(Measure.KCAL, sameAsLogged ? null : w.getKcal())
            .measure(Measure.DISTANCE_M, sameAsLogged ? null : w.getDistanceM())
            .measure(Measure.COUNT, sameAsLogged ? null : 1)
            .measure(Measure.AVG_HR, w.getAvgHr())
            .recordedAt(w.getCreatedAt())
            .build();
    }

    private static String kind(String activityType) {
        return SportWorkoutKinds.isGym(activityType) ? "erősítő edzés"
            : SportKindNames.of(SportWorkoutKinds.sportOf(activityType));
    }
}
