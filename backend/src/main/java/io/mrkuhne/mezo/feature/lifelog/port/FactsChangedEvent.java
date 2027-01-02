package io.mrkuhne.mezo.feature.lifelog.port;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import java.time.LocalDate;
import java.util.EnumSet;
import java.util.Objects;
import java.util.Set;
import java.util.SortedSet;
import java.util.TreeSet;
import java.util.UUID;
import java.util.function.Predicate;

/** What changed for one owner in the last few seconds; every kind keeps its own days. */
public record FactsChangedEvent(UUID userId, Set<Change> changes) {

    /**
     * One kind that changed: a fact, or something that is standing.
     *
     * @param from  the first day it is about; null when it belongs to no single day (a weekly slot, a goal, a plan)
     * @param to    the last one; null with a {@code from} when it has no end yet (recovery that still lasts)
     */
    public record Change(FactType type, StandingType standing, LocalDate from, LocalDate to) {

        public static Change of(FactType type, LocalDate from, LocalDate to) {
            return new Change(type, null, from, to);
        }

        public static Change of(StandingType standing) {
            return new Change(null, standing, null, null);
        }

        private boolean touches(LocalDate first, LocalDate last) {
            return from == null || !from.isAfter(last) && (to == null || !to.isBefore(first));
        }
    }

    /** Whether one of these kinds of facts may be another than it was on one of these days. */
    public boolean touches(Predicate<FactType> kinds, LocalDate first, LocalDate last) {
        return changes.stream().filter(change -> isFact(change, kinds)).anyMatch(change -> change.touches(first, last));
    }

    /** The days of the range these kinds of facts changed on; a change that belongs to no single day names none. */
    public SortedSet<LocalDate> days(Predicate<FactType> kinds, LocalDate first, LocalDate last) {
        SortedSet<LocalDate> days = new TreeSet<>();
        changes.stream().filter(change -> isFact(change, kinds) && change.from() != null && change.touches(first, last))
            .forEach(change -> {
                LocalDate start = change.from().isBefore(first) ? first : change.from();
                LocalDate end = change.to() == null || change.to().isAfter(last) ? last : change.to();
                start.datesUntil(end.plusDays(1)).forEach(days::add);
            });
        return days;
    }

    public Set<FactType> types() {
        Set<FactType> types = EnumSet.noneOf(FactType.class);
        changes.stream().map(Change::type).filter(Objects::nonNull).forEach(types::add);
        return types;
    }

    public Set<StandingType> standing() {
        Set<StandingType> standing = EnumSet.noneOf(StandingType.class);
        changes.stream().map(Change::standing).filter(Objects::nonNull).forEach(standing::add);
        return standing;
    }

    private static boolean isFact(Change change, Predicate<FactType> kinds) {
        return change.type() != null && kinds.test(change.type());
    }
}
