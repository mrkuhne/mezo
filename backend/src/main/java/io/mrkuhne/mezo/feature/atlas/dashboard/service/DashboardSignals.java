package io.mrkuhne.mezo.feature.atlas.dashboard.service;

import java.time.LocalDate;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * What the dashboard rules read beyond the living state: unseen events and the routine streak. {@code unseen} is
 * newest first. {@code ritualStreak} counts consecutive closed days ending today (or yesterday while today is still
 * open); 0 when none.
 */
public record DashboardSignals(List<Hit> unseen, int ritualStreak, LocalDate ritualFrom) {

    /** One unseen event: {@code type} is a core event type, {@code objectId} the discovery / experiment / review id. */
    public record Hit(UUID eventId, String type, UUID objectId, Instant occurredAt) {
    }

    public static DashboardSignals none() {
        return new DashboardSignals(List.of(), 0, null);
    }
}
