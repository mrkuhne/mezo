package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.lifelog.fact.DailySeries;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import java.util.Set;

/**
 * What a {@link MetricKey} reads from the record (mezo-r36n9.585). Most are one recipe over the facts of a day. The rest
 * are worked out in {@link MetricSeriesService} from several days or kinds; they say here which numbers they stand on,
 * so the guard can tell a logged number nobody looks at.
 *
 * @param recipe null when the number is worked out
 */
public record MetricReading(DailySeries recipe, Set<FactType> types, Set<Measure> measures) {

    /** Reads no logged number: the calendar, the app's own score, or a signal drawn from his texts. */
    static final MetricReading NO_FACT = new MetricReading(null, Set.of(), Set.of());

    static MetricReading of(DailySeries recipe) {
        return new MetricReading(recipe, recipe.types(), Set.copyOf(recipe.measures()));
    }

    static MetricReading workedOut(Set<FactType> types, Set<Measure> measures) {
        return new MetricReading(null, types, measures);
    }
}
