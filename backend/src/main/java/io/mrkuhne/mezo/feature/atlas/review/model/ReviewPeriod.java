package io.mrkuhne.mezo.feature.atlas.review.model;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;

/**
 * A period in the owner's calendar. {@code from} and {@code to} are calendar days of his zone, both inclusive;
 * {@code dataTo} is the last day that can have data yet (today for a running period, {@code to} for a completed one).
 */
public record ReviewPeriod(String kind, LocalDate from, LocalDate to, LocalDate dataTo, boolean completed) {

    public static final String WEEK = "week";
    public static final String MONTH = "month";
    public static final String YEAR = "year";
    public static final String CUSTOM = "custom";

    /** Calendar days in the whole period. */
    public int days() {
        return (int) ChronoUnit.DAYS.between(from, to) + 1;
    }

    /** Calendar days up to the last day that can have data. */
    public int dataDays() {
        return (int) ChronoUnit.DAYS.between(from, dataTo) + 1;
    }

    /** The first instant of the period in the owner's zone (a day boundary is local midnight, DST-safe). */
    public Instant startInstant(ZoneId zone) {
        return from.atStartOfDay(zone).toInstant();
    }

    /** The first instant after the period in the owner's zone. */
    public Instant endInstantExclusive(ZoneId zone) {
        return to.plusDays(1).atStartOfDay(zone).toInstant();
    }

    public String key() {
        return kind + ":" + from + ".." + to;
    }
}
