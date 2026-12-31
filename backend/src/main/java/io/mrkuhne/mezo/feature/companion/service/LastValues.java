package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import java.time.LocalDate;
import java.util.List;
import java.util.stream.Collectors;

/** The last night, weight, meal and check-in, when the days a text is shown have none of them. */
final class LastValues {

    /** An older one is left out: it says nothing about the days now (mezo-r36n9.468). */
    static final int MAX_DAYS = 14;
    static final List<FactType> TYPES = List.of(FactType.SLEEP, FactType.WEIGHT, FactType.MEAL, FactType.CHECK_IN);

    private LastValues() {
    }

    /** {@code facts} in the order they happened, read back {@link #MAX_DAYS} days. */
    static List<LifeFact> of(List<LifeFact> facts, ContextProfile profile, LocalDate day) {
        LocalDate shownFrom = day.plusDays(profile.firstDay().orElse(0));
        return TYPES.stream().filter(profile::shows)
            .filter(type -> facts.stream().noneMatch(f -> f.type() == type && !f.day().isBefore(shownFrom)))
            .flatMap(type -> facts.stream().filter(f -> f.type() == type).reduce((a, b) -> b).stream()).toList();
    }

    static String line(List<LifeFact> values) {
        return "Utoljára: " + values.stream().map(f -> f.day() + ": " + f.headline()).collect(Collectors.joining("; "));
    }
}
