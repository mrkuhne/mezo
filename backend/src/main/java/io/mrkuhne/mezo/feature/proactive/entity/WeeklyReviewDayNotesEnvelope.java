package io.mrkuhne.mezo.feature.proactive.entity;

import com.fasterxml.jackson.annotation.JsonInclude;
import java.time.LocalDate;
import java.util.List;

/**
 * Typed jsonb envelope for {@code weekly_review.day_notes} (spec §5, mezo-p2tr): one short
 * companion note per day the answer chose to comment on — dates outside the review's own week
 * are filtered at parse time, never persisted here.
 *
 * @param shortForm true on the short review of a tier without the full one; absent on every other
 */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record WeeklyReviewDayNotesEnvelope(List<DayNote> notes, Boolean shortForm) {

    public WeeklyReviewDayNotesEnvelope(List<DayNote> notes) {
        this(notes, null);
    }

    public record DayNote(LocalDate date, String note) {
    }
}
