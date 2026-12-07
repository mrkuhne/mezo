package io.mrkuhne.mezo.feature.meal.service.kaja;

import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.Set;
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
 * @param omega3Days    days of the last three (today included) with an omega-3 food; null = too little data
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
    Integer sensitivityHits,
    Integer omega3Days
) {

    /** Step-1 shape: no omega-3 look-back. */
    public KajaDayInput(List<Line> lines, List<Meal> meals, Map<String, Double> targets, Integer waterMl,
                        List<LocalTime> workoutEnds, LocalTime medianBedtime, int loggedDays, List<Window> planWindows,
                        LocalTime now, Boolean alcoholMarked, Integer sensitivityHits) {
        this(lines, meals, targets, waterMl, workoutEnds, medianBedtime, loggedDays, planWindows, now, alcoholMarked,
            sensitivityHits, null);
    }

    /**
     * One scored line (a pantry item, a recipe ingredient or an estimate) — facts nullable, category null on estimates.
     * Step 2: {@code grams} (null for discrete units), {@code micros} from the food composition table (null = the line
     * matched no food), {@code tags} (veg, fruit, legume, wholegrain, omega3, processed_meat, fried; null = unknown).
     */
    public record Line(UUID mealId, double kcal, double p, double c, double f, Double fiberG, Double sugarG,
                       Double saltG, Double satfatG, Short nova, String category, Double grams,
                       Map<String, Double> micros, Set<String> tags) {

        /** Step-1 shape: no grams, micros or tags. */
        public Line(UUID mealId, double kcal, double p, double c, double f, Double fiberG, Double sugarG,
                    Double saltG, Double satfatG, Short nova, String category) {
            this(mealId, kcal, p, c, f, fiberG, sugarG, saltG, satfatG, nova, category, null, null, null);
        }
    }

    /** One meal: local time and the sums the glucose band reads. */
    public record Meal(UUID id, LocalTime at, double kcal, double p, double c, double f, double sugarG, double fiberG) {
    }

    public record Window(LocalTime from, LocalTime to) {
    }
}
