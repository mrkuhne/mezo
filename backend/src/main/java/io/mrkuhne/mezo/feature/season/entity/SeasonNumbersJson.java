package io.mrkuhne.mezo.feature.season.entity;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * The consequences of one season draft (the contract's {@code SeasonNumbers}) — every value computed by the goal
 * engine, the sleep rule or the feasibility band; {@code null} where the server cannot compute it. Stored as the
 * {@code season_revision.before} / {@code after} jsonb snapshots.
 */
public record SeasonNumbersJson(
    int trainDayKcal,
    Integer restDayKcal,       // null when gym + sport days cover all seven weekdays
    int proteinG,
    int carbsTrainG,
    int sleepNeedMin,
    String bedtime,
    LocalDate targetDate,      // cut / bulk only
    Integer weeksToTarget,     // cut / bulk only
    String paceVerdict,        // feasible | warnings | aggressive; cut / bulk only
    BigDecimal kgPerWeek,      // signed planned weekly change; cut / bulk only
    BigDecimal bandLowKg,      // maintain only
    BigDecimal bandHighKg,     // maintain only
    int gymPerWeek,
    int sportPerWeek,
    Integer weekKcal,          // the seven weekdays' served targets, each with its own sessions (a gym + sport day both)
    Integer trainSportDayKcal, // a gym + sport day's target; null when no weekday carries both (or an older snapshot)
    java.util.List<Day> days,  // Monday..Sunday in the draft's nutrition mode (Rutin); null in an older snapshot
    Macro macro                // the diet-style step (mezo-r36n9.339); null outside a Rutin preview / older snapshot
) {

    /** The recommended style, its reason codes and every style's grams for the week's average day. */
    public record Macro(String recommended, java.util.List<String> reasons, java.util.List<StyleGrams> styles) {
    }

    public record StyleGrams(String style, int proteinG, int carbsG, int fatG) {
    }

    /** One weekday as planned: its targets and the movement credited. */
    public record Day(int kcal, int proteinG, int carbsG, int fatG, int movementKcal) {
    }

    public SeasonNumbersJson(int trainDayKcal, Integer restDayKcal, int proteinG, int carbsTrainG, int sleepNeedMin,
                             String bedtime, LocalDate targetDate, Integer weeksToTarget, String paceVerdict,
                             BigDecimal kgPerWeek, BigDecimal bandLowKg, BigDecimal bandHighKg, int gymPerWeek,
                             int sportPerWeek, Integer weekKcal, Integer trainSportDayKcal) {
        this(trainDayKcal, restDayKcal, proteinG, carbsTrainG, sleepNeedMin, bedtime, targetDate, weeksToTarget,
            paceVerdict, kgPerWeek, bandLowKg, bandHighKg, gymPerWeek, sportPerWeek, weekKcal, trainSportDayKcal, null);
    }

    public SeasonNumbersJson(int trainDayKcal, Integer restDayKcal, int proteinG, int carbsTrainG, int sleepNeedMin,
                             String bedtime, LocalDate targetDate, Integer weeksToTarget, String paceVerdict,
                             BigDecimal kgPerWeek, BigDecimal bandLowKg, BigDecimal bandHighKg, int gymPerWeek,
                             int sportPerWeek, Integer weekKcal, Integer trainSportDayKcal, java.util.List<Day> days) {
        this(trainDayKcal, restDayKcal, proteinG, carbsTrainG, sleepNeedMin, bedtime, targetDate, weeksToTarget,
            paceVerdict, kgPerWeek, bandLowKg, bandHighKg, gymPerWeek, sportPerWeek, weekKcal, trainSportDayKcal, days,
            null);
    }
}
