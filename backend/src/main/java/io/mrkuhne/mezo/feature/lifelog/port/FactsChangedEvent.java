package io.mrkuhne.mezo.feature.lifelog.port;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import java.time.LocalDate;
import java.util.Set;
import java.util.UUID;

/**
 * What changed for one owner in the last few seconds.
 *
 * @param from     the first day that changed; null when nothing changed that belongs to a day
 * @param to       the last one; null with a {@code from} when the change has no end yet (recovery that still lasts)
 * @param undated  something changed that belongs to no single day: a weekly slot, a goal, a plan
 */
public record FactsChangedEvent(UUID userId, LocalDate from, LocalDate to, boolean undated, Set<FactType> types,
                                Set<StandingType> standing) {

    /** Whether what is true about the day may have changed. */
    public boolean touches(LocalDate day) {
        return undated || from != null && !day.isBefore(from) && (to == null || !day.isAfter(to));
    }
}
