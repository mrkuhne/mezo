package io.mrkuhne.mezo.feature.lifelog.fact;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.function.DoubleBinaryOperator;
import java.util.function.Function;
import java.util.function.Predicate;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/**
 * How the facts of a day become one number, written down as data (mezo-r36n9.585, spec §6): which kinds of fact, which
 * number of theirs, and how several in one day come together. A day without the number has no value; it is never a zero.
 * Only what happened counts: a plan or a skipped item carries its number, but nothing was done.
 *
 * @param measures the numbers it stands on; the first one a fact knows counts
 */
public record DailySeries(Set<FactType> types, List<Measure> measures, Fold fold, boolean zeroIsNoData,
                          Predicate<LifeFact> leftOut) {

    private static final double MINUTES_PER_HOUR = 60.0;

    /** How several numbers of one day come together. */
    public enum Fold {
        SUM(Double::sum), MEAN(Double::sum), MAX(Math::max),
        /** One per fact, whatever it says. */
        COUNT(Double::sum),
        /** The latest hour of the day; it reads the fact's clock, not a number of its. */
        LATEST_HOUR(Math::max);

        private final DoubleBinaryOperator together;

        Fold(DoubleBinaryOperator together) {
            this.together = together;
        }
    }

    public static DailySeries sum(Measure measure, FactType... types) {
        return of(Fold.SUM, List.of(measure), types);
    }

    public static DailySeries mean(Measure measure, FactType... types) {
        return of(Fold.MEAN, List.of(measure), types);
    }

    public static DailySeries max(Measure measure, FactType... types) {
        return of(Fold.MAX, List.of(measure), types);
    }

    public static DailySeries count(FactType... types) {
        return of(Fold.COUNT, List.of(Measure.COUNT), types);
    }

    public static DailySeries latestHour(FactType... types) {
        return of(Fold.LATEST_HOUR, List.of(Measure.CLOCK_HOUR), types);
    }

    private static DailySeries of(Fold fold, List<Measure> measures, FactType... types) {
        return new DailySeries(Set.of(types), measures, fold, false, fact -> false);
    }

    /** A zero is a missing reading here (the watch was off, nothing was weighed), not a real nothing. */
    public DailySeries aboveZero() {
        return new DailySeries(types, measures, fold, true, leftOut);
    }

    public DailySeries except(Predicate<LifeFact> these) {
        return new DailySeries(types, measures, fold, zeroIsNoData, leftOut.or(these));
    }

    /** The number to take from a fact that does not know the one before it. */
    public DailySeries orElse(Measure next) {
        List<Measure> both = Stream.concat(measures.stream(), Stream.of(next)).toList();
        return new DailySeries(types, both, fold, zeroIsNoData, leftOut);
    }

    /** The value of each day that has one, earliest first. */
    public Map<LocalDate, Double> of(List<LifeFact> facts) {
        Map<LocalDate, List<Double>> perDay = facts.stream()
            .filter(f -> types.contains(f.type()) && f.status() == FactStatus.DONE && !leftOut.test(f))
            .collect(Collectors.groupingBy(LifeFact::day, TreeMap::new,
                Collectors.flatMapping(f -> Stream.ofNullable(number().apply(f)),
                    Collectors.toCollection(ArrayList::new))));
        Map<LocalDate, Double> series = new TreeMap<>();
        perDay.forEach((day, values) -> {
            if (!values.isEmpty()) {
                double together = values.stream().mapToDouble(Double::doubleValue).reduce(fold.together).orElseThrow();
                double value = fold == Fold.MEAN ? together / values.size() : together;
                if (!zeroIsNoData || value > 0) {
                    series.put(day, value);
                }
            }
        });
        return series;
    }

    private Function<LifeFact, Double> number() {
        return switch (fold) {
            case COUNT -> fact -> 1.0;
            case LATEST_HOUR -> fact -> hour(fact.at());
            default -> fact -> measures.stream().map(fact.measures()::get).filter(v -> v != null).findFirst()
                .orElse(null);
        };
    }

    private static Double hour(LocalTime at) {
        return at == null ? null : at.getHour() + at.getMinute() / MINUTES_PER_HOUR;
    }
}
