package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.fact.DailySeries;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/**
 * The numbers of the record for what counts instead of writing: pattern engine, flags, life goals (mezo-r36n9.585).
 * It stands on the fact readers alone, not on {@link LifeContext}: what is in force now (weight trend, capacity) is
 * itself computed from series, and would otherwise need itself. A source that cannot be read fails the call; a series
 * with a hole in it would be taken for the truth.
 */
@Service
@RequiredArgsConstructor
public class FactSeries {

    private final List<FactReader> readers;

    public Map<LocalDate, Double> series(UUID user, DailySeries recipe, LocalDate from, LocalDate to) {
        return recipe.of(facts(user, recipe.types(), from, to));
    }

    /** The facts themselves, kind by kind, for a number that one kind alone does not give. */
    public List<LifeFact> facts(UUID user, Set<FactType> types, LocalDate from, LocalDate to) {
        return readers.stream().filter(r -> types.contains(r.type())).flatMap(r -> r.read(user, from, to).stream())
            .toList();
    }
}
