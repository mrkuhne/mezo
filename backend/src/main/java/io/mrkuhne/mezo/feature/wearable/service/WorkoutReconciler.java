package io.mrkuhne.mezo.feature.wearable.service;

import io.mrkuhne.mezo.feature.train.service.LoggedSession;
import io.mrkuhne.mezo.feature.train.service.sport.SportWorkoutKinds;
import io.mrkuhne.mezo.feature.wearable.config.WearableProperties;
import java.time.Duration;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

/**
 * Read-time matcher between a Health workout and the sessions the owner logged in train (Boop B1,
 * mezo-r36n9.11). Pure: no I/O, so a session logged after the sync still matches. A candidate
 * matches when its time fits (overlap of at least {@code reconcileMinOverlapRatio} of the SHORTER
 * interval, or starts at most {@code reconcileMaxStartGapMinutes} apart) AND the activity fits, or when it is a
 * logged sport over nearly the same window (80 % of the LONGER one), whatever its kind;
 * among several a fitting activity wins, then the largest overlap (ties: the closer start). A candidate without a start
 * (sport with no clock time) never matches; one without an end matches on the start gap only.
 */
@Component
public class WorkoutReconciler {

    private static final Set<String> STRENGTH = Set.of("strength", "hiit", "other", "traditionalstrengthtraining", "functionalstrengthtraining",
        "highintensityintervaltraining", "crosstraining");
    private static final String SPORT_VOLLEYBALL = "volleyball";
    private static final String OTHER = "other";
    private static final Set<String> STRENGTH_LIKE_SPORTS = Set.of("cross", "trx");

    /** The share of the longer interval two windows must share to be the same session regardless of kind. */
    private static final double SAME_WINDOW_SHARE = 0.8;

    private final double minOverlapRatio;
    private final long maxStartGapMinutes;

    @Autowired
    public WorkoutReconciler(WearableProperties props) {
        this(props.reconcileMinOverlapRatio(), props.reconcileMaxStartGapMinutes());
    }

    public WorkoutReconciler(double minOverlapRatio, long maxStartGapMinutes) {
        this.minOverlapRatio = minOverlapRatio;
        this.maxStartGapMinutes = maxStartGapMinutes;
    }

    /** The Health side of the match; kcal / avgHr ride along for the caller, the matcher ignores them. */
    public record HealthWorkout(String activityType, Instant start, Instant end, Integer kcal, Integer avgHr) {}

    /** The logged session this Health workout is, or empty. */
    public Optional<LoggedSession> match(HealthWorkout workout, List<LoggedSession> sessions) {
        if (workout.start() == null || workout.end() == null || !workout.end().isAfter(workout.start())) {
            return Optional.empty();
        }
        return sessions.stream()
            .filter(s -> s.start() != null
                && (activityFits(workout.activityType(), s) && timeFits(workout, s) || sameWindow(workout, s)))
            .max(Comparator.<LoggedSession, Boolean>comparing(s -> activityFits(workout.activityType(), s))
                .thenComparingLong(s -> overlapMillis(workout, s))
                .thenComparing(Comparator.<LoggedSession>comparingLong(s -> startGapMillis(workout, s)).reversed()));
    }

    private boolean timeFits(HealthWorkout w, LoggedSession s) {
        if (startGapMillis(w, s) <= Duration.ofMinutes(maxStartGapMinutes).toMillis()) {
            return true;
        }
        if (s.end() == null) {
            return false;
        }
        long shorter = Math.min(Duration.between(w.start(), w.end()).toMillis(),
            Duration.between(s.start(), s.end()).toMillis());
        return shorter > 0 && overlapMillis(w, s) >= minOverlapRatio * shorter;
    }

    /**
     * A logged sport over (nearly) the same window is this workout whatever the kind (mezo-r36n9.547): he may have
     * named an imported „strength” workout „Röplabda”. A session whose kind fits still wins over it.
     */
    private static boolean sameWindow(HealthWorkout w, LoggedSession s) {
        if (s.kind() != LoggedSession.Kind.SPORT || s.end() == null) {
            return false;
        }
        long longer = Math.max(Duration.between(w.start(), w.end()).toMillis(),
            Duration.between(s.start(), s.end()).toMillis());
        return overlapMillis(w, s) >= SAME_WINDOW_SHARE * longer;
    }

    private static long overlapMillis(HealthWorkout w, LoggedSession s) {
        if (s.end() == null) {
            return 0;
        }
        Instant from = w.start().isAfter(s.start()) ? w.start() : s.start();
        Instant to = w.end().isBefore(s.end()) ? w.end() : s.end();
        return Math.max(0, Duration.between(from, to).toMillis());
    }

    private static long startGapMillis(HealthWorkout w, LoggedSession s) {
        return Math.abs(Duration.between(w.start(), s.start()).toMillis());
    }

    private static boolean activityFits(String activityType, LoggedSession s) {
        String a = activityType == null ? "" : activityType.toLowerCase(Locale.ROOT);
        return switch (s.kind()) {
            case GYM -> STRENGTH.contains(a);
            case SPORT -> {
                String sport = s.sport() == null ? SPORT_VOLLEYBALL : s.sport().toLowerCase(Locale.ROOT);
                // Boop Sport S2 (mezo-r36n9.202): a logged sport pairs with its own Health type (or Health "other");
                // only cross / TRX (often recorded as a strength workout) keep the strength set — before, every
                // non-volleyball sport fell to STRENGTH, so a logged run paired with a gym workout.
                yield OTHER.equals(a) || SportWorkoutKinds.fitsSport(a, sport)
                    || (STRENGTH_LIKE_SPORTS.contains(sport) && STRENGTH.contains(a));
            }
        };
    }
}
