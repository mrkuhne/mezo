package io.mrkuhne.mezo.feature.lifelog.port;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/**
 * Reads one kind of fact (mezo-r36n9.585, spec §5.1). Exactly one implementation per {@link FactType}, in the
 * {@code service} package of the domain that owns the data: that is the only place where the fact gets its wording.
 */
public interface FactReader {

    FactType type();

    /** The facts of the owner's days {@code [from, to]}, oldest first; empty when nothing is logged. */
    List<LifeFact> read(UUID user, LocalDate from, LocalDate to);
}
