package io.mrkuhne.mezo.feature.lifelog.fact;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.Collections;
import java.util.EnumMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/**
 * One logged (planned, skipped) thing of a day in the one form every AI feature reads (mezo-r36n9.585, spec §5.1).
 * {@code headline}, {@code detail} and {@code note} are written once, by the domain that owns the data; nobody formats
 * a fact again.
 *
 * @param at         the owner's clock time, or null when the fact has none
 * @param headline   the short form, enough for an older day
 * @param detail     what a close look adds; "" when nothing. Worked-out values stay out of both texts, the assembler
 *                   writes them from {@code measures}
 * @param note       the owner's own words on it; "" without any. Kept apart because a learning pause and the
 *                   planning helpers leave out the words, not the fact
 * @param measures   its numbers, only the known ones
 * @param recordedAt when it was logged (a late log is later than its day)
 * @param kind       the code of what it was where one type holds several (the sport's), for whoever counts facts; ""
 *                   without one. The texts already say it in words
 * @param settled    the app settled it by itself, from another log or because the day was over: it is told, but no text
 *                   is written again for it
 */
public record LifeFact(FactType type, UUID sourceId, LocalDate day, LocalTime at, FactStatus status, String headline,
                       String detail, String note, Map<Measure, Double> measures, Instant recordedAt, String kind,
                       boolean settled) {

    public LifeFact {
        if (type == null || day == null || headline == null || headline.isBlank()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("LIFELOG_FACT_INCOMPLETE").build(),
                HttpStatus.INTERNAL_SERVER_ERROR);
        }
        status = status == null ? FactStatus.DONE : status;
        headline = headline.strip();
        detail = detail == null ? "" : detail.strip();
        note = note == null ? "" : note.strip();
        kind = kind == null ? "" : kind.strip();
        measures = measures == null || measures.isEmpty() ? Map.of()
            : Collections.unmodifiableMap(new EnumMap<>(measures));
    }

    /** The same fact told with these words: a reader may keep some of the owner's own words closed. */
    public LifeFact withWords(String shownHeadline, String shownNote) {
        return new LifeFact(type, sourceId, day, at, status, shownHeadline, detail, shownNote, measures, recordedAt,
            kind, settled);
    }

    public static Builder of(FactType type, UUID sourceId, LocalDate day) {
        return new Builder(type, sourceId, day);
    }

    /** The same fact for a reader the owner's own words are not for. */
    public LifeFact withoutNote() {
        return note.isEmpty() ? this
            : new LifeFact(type, sourceId, day, at, status, headline, detail, "", measures, recordedAt, kind,
                settled);
    }

    /** Fills a fact step by step; an unknown (null) value is simply left out. */
    public static final class Builder {
        private final FactType type;
        private final UUID sourceId;
        private final LocalDate day;
        private final Map<Measure, Double> measures = new EnumMap<>(Measure.class);
        private LocalTime at;
        private FactStatus status = FactStatus.DONE;
        private String headline;
        private String detail;
        private String note;
        private Instant recordedAt;
        private String kind;
        private boolean settled;

        private Builder(FactType type, UUID sourceId, LocalDate day) {
            this.type = type;
            this.sourceId = sourceId;
            this.day = day;
        }

        public Builder at(LocalTime value) {
            at = value;
            return this;
        }

        public Builder status(FactStatus value) {
            status = value;
            return this;
        }

        public Builder headline(String value) {
            headline = value;
            return this;
        }

        public Builder detail(String value) {
            detail = value;
            return this;
        }

        public Builder note(String value) {
            note = value;
            return this;
        }

        public Builder measure(Measure measure, Number value) {
            if (value != null) {
                measures.put(measure, value.doubleValue());
            }
            return this;
        }

        public Builder recordedAt(Instant value) {
            recordedAt = value;
            return this;
        }

        public Builder kind(String value) {
            kind = value;
            return this;
        }

        /** Not something the owner did or said: the app worked it out by itself. */
        public Builder settled(boolean value) {
            settled = value;
            return this;
        }

        public LifeFact build() {
            return new LifeFact(type, sourceId, day, at, status, headline, detail, note, measures, recordedAt, kind,
                settled);
        }
    }
}
