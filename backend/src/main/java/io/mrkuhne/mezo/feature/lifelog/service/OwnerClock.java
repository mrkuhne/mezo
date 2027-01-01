package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.config.OwnerZoneProperties;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/**
 * Which day and clock time an instant is for the owner (mezo-r36n9.585). Every fact reader dates its records here, so
 * a line written just after midnight belongs to the same day everywhere.
 */
@Component
@RequiredArgsConstructor
public class OwnerClock {

    private final OwnerZoneProperties properties;
    private final ObjectProvider<Clock> clockProvider;

    public ZoneId zone() {
        return ZoneId.of(properties.zone());
    }

    public LocalDate today() {
        return LocalDate.now(clock().withZone(zone()));
    }

    /** The clock time to the minute, or null without an instant. */
    public LocalTime timeOf(Instant at) {
        return at == null ? null : at.atZone(zone()).toLocalTime().truncatedTo(ChronoUnit.MINUTES);
    }

    /** The clock time when the instant falls on the day; null otherwise (yesterday's habit ticked this morning). */
    public LocalTime timeOn(LocalDate day, Instant at) {
        return at != null && dayOf(at).equals(day) ? timeOf(at) : null;
    }

    public LocalDate dayOf(Instant at) {
        return at == null ? null : at.atZone(zone()).toLocalDate();
    }

    public Instant now() {
        return clock().instant();
    }

    private Clock clock() {
        return clockProvider.getIfAvailable(Clock::systemUTC);
    }

    /** The first moment of the owner's day. */
    public Instant startOf(LocalDate day) {
        return day.atStartOfDay(zone()).toInstant();
    }
}
