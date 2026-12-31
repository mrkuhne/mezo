package io.mrkuhne.mezo.feature.companion.reflection.service;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;

/**
 * mezo-r36n9.599: a test plan's two series as plain days — did the cause happen, did the CLAIMED
 * effect show. Pure arithmetic over the same series the nightly evaluator correlates, so the page
 * and the engine always talk about the same days.
 *
 * <p>Each series is split at its own median over the days that have both sides. A day exactly on the
 * median is „usual”, so the named side („hosszabb alvás”) is strictly beyond it; only when nothing
 * lies strictly beyond (many equal days at the edge) does the named side take the usual value in too.
 * A series that never changes has no two sides: its marks stay null, nothing can be compared.
 */
record PatternObservationDays(List<Day> days, Split causeSplit, Split effectSplit) {

    record Day(LocalDate date, Double causeValue, Double effectValue, Boolean cause, Boolean effect) {
        boolean paired() {
            return causeValue != null && effectValue != null;
        }

        Boolean supports() {
            return cause == null || effect == null ? null : cause.equals(effect);
        }
    }

    /** Where a series divides and which side is the named one. */
    record Split(double at, boolean high, boolean inclusive, boolean constant) {
        Boolean named(Double v) {
            if (v == null || constant) {
                return null;
            }
            int c = Double.compare(v, at);
            return (inclusive && c == 0) || (high ? c > 0 : c < 0);
        }
    }

    /**
     * @param effect already read up to {@code to + lagDays}
     * @param claimHigh does the pattern claim the HIGH side of the effect (a positive link)
     */
    static PatternObservationDays of(Map<LocalDate, Double> cause, Map<LocalDate, Double> effect, int lagDays,
                                     boolean causeBinary, boolean effectBinary, boolean claimHigh,
                                     LocalDate from, LocalDate to) {
        var dates = new TreeSet<LocalDate>(cause.keySet());
        effect.keySet().forEach(d -> dates.add(d.minusDays(lagDays)));
        dates.removeIf(d -> d.isBefore(from) || d.isAfter(to));
        List<LocalDate> paired = dates.stream()
                .filter(d -> cause.get(d) != null && effect.get(d.plusDays(lagDays)) != null).toList();
        Split causeSplit = split(paired.stream().map(cause::get).toList(), causeBinary, true);
        Split effectSplit = split(paired.stream().map(d -> effect.get(d.plusDays(lagDays))).toList(),
                effectBinary, claimHigh);
        var days = new ArrayList<Day>();
        for (LocalDate date : dates) {
            Double c = cause.get(date);
            Double e = effect.get(date.plusDays(lagDays));
            if (c != null || e != null) {
                days.add(new Day(date, c, e, causeSplit.named(c), effectSplit.named(e)));
            }
        }
        return new PatternObservationDays(List.copyOf(days), causeSplit, effectSplit);
    }

    private static Split split(List<Double> values, boolean binary, boolean high) {
        List<Double> sorted = values.stream().sorted().toList();
        if (sorted.isEmpty() || Double.compare(sorted.getFirst(), sorted.getLast()) == 0) {
            return new Split(sorted.isEmpty() ? 0 : sorted.getFirst(), high, false, true);
        }
        if (binary) {
            return new Split(0.5, high, false, false);
        }
        int n = sorted.size();
        double median = n % 2 == 1 ? sorted.get(n / 2) : (sorted.get(n / 2 - 1) + sorted.get(n / 2)) / 2;
        boolean beyond = high ? sorted.getLast() > median : sorted.getFirst() < median;
        return new Split(median, high, !beyond, false);
    }

    /** Days with both sides recorded, oldest first; comparable or not. */
    List<Day> paired() {
        return days.stream().filter(Day::paired).toList();
    }

    /** Days whose two sides are both known AND comparable, oldest first. */
    List<Day> counted() {
        return days.stream().filter(d -> d.supports() != null).toList();
    }

    /** Share of supporting days in the earlier and the later half; empty until there are twice {@code need}. */
    List<Double> trend(int need) {
        List<Day> counted = counted();
        if (counted.size() < 2 * need) {
            return List.of();
        }
        int half = counted.size() / 2;
        return List.of(share(counted.subList(0, half)), share(counted.subList(half, counted.size())));
    }

    private static double share(List<Day> days) {
        return (double) days.stream().filter(Day::supports).count() / days.size();
    }

    /**
     * The days worth telling, newest first. While fewer than {@code need} can be compared: the newest five recorded.
     * After that up to three that speak for the pattern and two that speak against it.
     */
    List<Day> examples(int need) {
        List<Day> newest = counted().reversed();
        if (newest.size() < need) {
            return paired().reversed().stream().limit(5).toList();
        }
        var picked = new ArrayList<Day>(newest.stream().filter(Day::supports).limit(3).toList());
        newest.stream().filter(d -> !d.supports()).limit(2).forEach(picked::add);
        picked.sort(java.util.Comparator.comparing(Day::date).reversed());
        return List.copyOf(picked);
    }
}
