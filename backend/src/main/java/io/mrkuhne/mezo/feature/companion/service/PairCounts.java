package io.mrkuhne.mezo.feature.companion.service;

import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * A few candidate pairs counted in code for the hypothesis proposer (mezo-r36n9.573): it counted 14-19 rows by hand and
 * paired a dinner with the night on the same row. {@code sleepH} of a date is the night that ENDED that morning.
 */
final class PairCounts {

    private static final double LATE_MEAL_HOUR = 21.0;
    private static final double SHORT_NIGHT_H = 6.5;
    /** Below this a group says nothing, so the pair stays out. */
    private static final int MIN_GROUP = 3;
    private static final DateTimeFormatter DAY = DateTimeFormatter.ofPattern("MM.dd");

    private PairCounts() {
    }

    static String render(Map<LocalDate, Double> lastMeal, Map<LocalDate, Double> sleepH,
            Map<LocalDate, Double> energy, Map<LocalDate, Double> stress, LocalDate from, LocalDate to) {
        List<String> lines = new ArrayList<>();
        addLateMeal(lines, lastMeal, sleepH, from, to);
        addAfterShortNight(lines, "az energia", sleepH, energy, from, to);
        addAfterShortNight(lines, "a stressz", sleepH, stress, from, to);
        return lines.isEmpty() ? "" : "SZÁMOLT EGYÜTTÁLLÁSOK (a rendszer számolta " + from.format(DAY) + " és "
                + to.format(DAY) + " között; együttjárás, nem ok):\n" + String.join("\n", lines);
    }

    private static void addLateMeal(List<String> lines, Map<LocalDate, Double> lastMeal,
            Map<LocalDate, Double> sleepH, LocalDate from, LocalDate to) {
        int late = 0;
        int lateShort = 0;
        int early = 0;
        int earlyShort = 0;
        List<String> lateNotShort = new ArrayList<>();
        List<String> earlyButShort = new ArrayList<>();
        for (LocalDate day = from; day.isBefore(to); day = day.plusDays(1)) {
            Double meal = lastMeal.get(day);
            Double night = sleepH.get(day.plusDays(1));
            if (meal == null || night == null) {
                continue;
            }
            boolean isShort = night < SHORT_NIGHT_H;
            if (meal >= LATE_MEAL_HOUR) {
                late++;
                if (isShort) {
                    lateShort++;
                } else {
                    lateNotShort.add(day.format(DAY));
                }
            } else {
                early++;
                if (isShort) {
                    earlyShort++;
                    earlyButShort.add(day.format(DAY));
                }
            }
        }
        if (late < MIN_GROUP || early < MIN_GROUP) {
            return;
        }
        lines.add("- 21:00 vagy későbbi utolsó étkezés: " + late + " ilyen napból " + lateShort
                + " után volt a következő éjszaka 6,5 óránál rövidebb; korábbi utolsó étkezés után " + early
                + " napból " + earlyShort + ". Kivételek (az étkezés napja): késői étkezés, mégsem rövid éjszaka: "
                + list(lateNotShort) + "; korai étkezés, mégis rövid éjszaka: " + list(earlyButShort) + ".");
    }

    private static void addAfterShortNight(List<String> lines, String what, Map<LocalDate, Double> sleepH,
            Map<LocalDate, Double> values, LocalDate from, LocalDate to) {
        List<Double> afterShort = new ArrayList<>();
        List<Double> afterLong = new ArrayList<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            Double night = sleepH.get(day);
            Double value = values.get(day);
            if (night != null && value != null) {
                (night < SHORT_NIGHT_H ? afterShort : afterLong).add(value);
            }
        }
        if (afterShort.size() < MIN_GROUP || afterLong.size() < MIN_GROUP) {
            return;
        }
        lines.add("- 6,5 óránál rövidebb előző éjszaka után (" + afterShort.size() + " nap) " + what + " átlaga "
                + average(afterShort) + ", hosszabb után (" + afterLong.size() + " nap) " + average(afterLong) + ".");
    }

    private static String average(List<Double> values) {
        return String.format(Locale.forLanguageTag("hu"), "%.1f",
                values.stream().mapToDouble(Double::doubleValue).average().orElseThrow());
    }

    private static String list(List<String> days) {
        return days.isEmpty() ? "nincs" : String.join(", ", days);
    }
}
