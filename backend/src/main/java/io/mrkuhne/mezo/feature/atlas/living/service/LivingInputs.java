package io.mrkuhne.mezo.feature.atlas.living.service;

import io.mrkuhne.mezo.feature.boop.service.BoopDay;
import io.mrkuhne.mezo.feature.boop.service.BoopScores;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * Everything the living state is derived from, read once. A source that could not be read (or that the owner switched
 * off in the data-use settings) is null / empty and listed in {@code withheld} or simply absent: it makes a state
 * {@code unknown} and lowers the confidence, it never fails the call.
 *
 * @param withheld    data domains the owner switched off for Atlas; their inputs are neither used nor counted missing
 * @param day         the Boop day, or null when it could not be assembled
 * @param scores      the Boop scores (regeneration, load), or null when recovery is withheld or unreadable
 * @param loadVerdict the capacity verdict word ({@code laza, rendben, szoros, túl sok}), or null
 * @param windows     the day's workout windows; null when training is withheld or unreadable
 */
public record LivingInputs(
    UUID owner, LocalDate date, boolean today, Instant now, ZoneId zone, LocalTime localNow, String lang,
    Set<String> withheld, BoopDay day, BoopScores.Scores scores, String loadVerdict, boolean calendarKnown,
    List<WorkoutWindowQueryService.Window> windows, boolean liveWorkout, Checkins checkins, Energy energy,
    HabitCount habits) {

    /** The configured slots, which of them are done on the day, and whether the mood domain was readable. */
    public record Checkins(boolean readable, List<LocalTime> slots, Set<LocalTime> done) {
        public boolean anyDone() {
            return !done.isEmpty();
        }
    }

    /** The day's latest check-in energy and the mean/sd of the days before it. */
    public record Energy(Integer latest, UUID latestCheckInId, Double mean, Double sd, int baselineDays) {
    }

    /** Habit rows of the day; {@code readable} false when the domain is withheld. */
    public record HabitCount(boolean readable, int planned, int done) {
    }
}
