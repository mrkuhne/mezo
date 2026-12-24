package io.mrkuhne.mezo.feature.wearable.service;

import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * Which pulse a day is judged by (mezo-r36n9.526). A watch writes a resting heart rate; a ring writes none, only
 * the heart rate of the night ({@code sleep_log.sleeping_hr}). A day uses <b>one kind</b>: the resting pulse when it
 * has one, else the night's. Its history holds only days of the same kind, so a baseline never mixes the two (a
 * night pulse runs lower than a daytime resting one, and comparing across kinds would fake a change).
 */
public final class PulseBasis {

    public enum Kind { RESTING, NIGHT }

    /** {@code today} is null when the day itself has no pulse; {@code history}: the same kind, oldest first. */
    public record Reading(Kind kind, Integer today, List<Integer> history) {
        public Reading {
            history = List.copyOf(history);
        }

        public boolean night() {
            return kind == Kind.NIGHT;
        }
    }

    private PulseBasis() {
    }

    /**
     * @param resting day → resting pulse ({@code daily_metric.resting_hr})
     * @param night   wake day → the night's pulse ({@code sleep_log.sleeping_hr})
     */
    public static Reading pick(LocalDate day, Map<LocalDate, Integer> resting, Map<LocalDate, Integer> night) {
        Kind kind = known(resting.get(day)) ? Kind.RESTING
            : known(night.get(day)) ? Kind.NIGHT
            : lastKnownKind(day, resting, night);
        Map<LocalDate, Integer> values = kind == Kind.RESTING ? resting : night;
        List<Integer> history = values.entrySet().stream()
            .filter(e -> e.getKey().isBefore(day) && known(e.getValue()))
            .sorted(Map.Entry.comparingByKey())
            .map(Map.Entry::getValue)
            .toList();
        Integer today = values.get(day);
        return new Reading(kind, known(today) ? today : null, history);
    }

    /** A day without a pulse still shows the series it would be compared to: the kind of the latest earlier day. */
    private static Kind lastKnownKind(LocalDate day, Map<LocalDate, Integer> resting, Map<LocalDate, Integer> night) {
        Optional<LocalDate> lastResting = last(day, resting);
        Optional<LocalDate> lastNight = last(day, night);
        if (lastNight.isPresent() && (lastResting.isEmpty() || lastNight.get().isAfter(lastResting.get()))) {
            return Kind.NIGHT;
        }
        return Kind.RESTING;
    }

    private static Optional<LocalDate> last(LocalDate day, Map<LocalDate, Integer> values) {
        return values.entrySet().stream()
            .filter(e -> e.getKey().isBefore(day) && known(e.getValue()))
            .map(Map.Entry::getKey)
            .max(Comparator.naturalOrder());
    }

    private static boolean known(Integer value) {
        return value != null && value > 0;
    }
}
