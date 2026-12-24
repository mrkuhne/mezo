package io.mrkuhne.mezo.feature.capacity.service;

import io.mrkuhne.mezo.common.wait.Waiting;
import io.mrkuhne.mezo.feature.capacity.config.CapacityProperties;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;

/** What the capacity's own results still wait for (mezo-r36n9.526); the targets are {@link LearningState}'s. */
public final class CapacityWaits {

    private CapacityWaits() {
    }

    /** Null once the base is learned: full days and labelled (closed or checked-in) days of what it needs. */
    public static Waiting learning(int fullDays, int labelledDays, CapacityProperties p) {
        if (!LearningState.of(fullDays, labelledDays, p)) {
            return null;
        }
        return Waiting.collecting(
            Waiting.count(fullDays, p.learning().minDays(), Waiting.Unit.DAY),
            Waiting.count(labelledDays, p.learning().minLabels(), Waiting.Unit.CLOSED_DAY));
    }

    /**
     * The week page's „Ebből tanulok": null when a pattern is shown; while the base is still learned the same two
     * counts as the day's; once it is learned and nothing was found, {@code noFinding}; null too while the
     * day still learns with both counts complete. The learning state is the one
     * of the week's latest day up to {@code today} (the first day for a week that lies ahead).
     */
    public static Waiting patterns(List<CapacityDay> week, boolean anyPattern, CapacityProperties p, LocalDate today) {
        if (anyPattern) {
            return null;
        }
        CapacityDay ref = week.stream().filter(d -> !d.date().isAfter(today)).max(Comparator.comparing(CapacityDay::date))
            .or(() -> week.stream().min(Comparator.comparing(CapacityDay::date))).orElse(null);
        if (ref == null) {
            return Waiting.noFinding();
        }
        Waiting learning = learning(ref.fullDays(), ref.labelledDays(), p);
        if (learning != null) {
            return learning;
        }
        // counts complete but the day still learns (no usable base yet): nothing honest to count or to conclude
        return ref.tanulo() ? null : Waiting.noFinding();
    }
}
