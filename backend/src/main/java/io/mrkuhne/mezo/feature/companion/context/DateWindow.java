package io.mrkuhne.mezo.feature.companion.context;

import java.time.LocalDate;

/**
 * Atlas 4.2 (mezo-r36n9.485.13): the days a question names, both ends included.
 *
 * @param explicit he named the period („múlt héten”, "in March" about the past): only that period's dated memories are
 *                 looked up. False = a hint („mostanában”, „két hete fáj”): the period's memories rank higher, nothing
 *                 is left out
 */
public record DateWindow(LocalDate from, LocalDate to, boolean explicit) {

    public DateWindow {
        if (to.isBefore(from)) {
            LocalDate earlier = to; // he may name the two ends in either order
            to = from;
            from = earlier;
        }
    }

    /** Both windows and everything between them; explicit only when both are. */
    DateWindow and(DateWindow other) {
        return new DateWindow(from.isBefore(other.from) ? from : other.from, to.isAfter(other.to) ? to : other.to,
                explicit && other.explicit);
    }

    /** One day more on each side: a late-evening talk or a summary written the next morning belongs to the period. */
    public DateWindow widened() {
        return new DateWindow(from.minusDays(1), to.plusDays(1), explicit);
    }
}
