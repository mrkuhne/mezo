package io.mrkuhne.mezo.feature.meal.service.kaja;

import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Everything the Kaja engine reads for one day — already resolved by the caller, so the engine stays pure.
 * A {@code null} means "no data" (the contributor hides), never zero.
 *
 * @param targets       goal key → effective target ({@link KajaGoalService} keys)
 * @param waterMl       the day's water log sum; null = nothing logged
 * @param workoutEnds   local end times of today's workouts; empty = rest day or no data
 * @param medianBedtime the median bedtime of the last 14 nights; null = fewer than 5 nights
 * @param loggedDays    days with a logged meal in the last 14
 * @param planWindows   the day plan's meal windows
 * @param now           local time now for today, null for a past day (the whole day has passed)
 * @param alcoholMarked the Napló alcohol marker; null = no entry
 * @param sensitivityHits meals today containing a food on the sensitivity list; null = no profile
 */
public record KajaDayInput(
    List<Line> lines,
    List<Meal> meals,
    Map<String, Double> targets,
    Integer waterMl,
    List<LocalTime> workoutEnds,
    LocalTime medianBedtime,
    int loggedDays,
    List<Window> planWindows,
    LocalTime now,
    Boolean alcoholMarked,
    Integer sensitivityHits
) {

    /** One scored line (a pantry item, a recipe ingredient or an estimate) — facts nullable, category null on estimates. */
    public record Line(UUID mealId, double kcal, double p, double c, double f, Double fiberG, Double sugarG,
                       Double saltG, Double satfatG, Short nova, String category) {
    }

    /** One meal: local time and the sums the glucose band reads. */
    public record Meal(UUID id, LocalTime at, double kcal, double p, double c, double f, double sugarG, double fiberG) {
    }

    public record Window(LocalTime from, LocalTime to) {
    }
}
