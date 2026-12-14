package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;

/** Settable clock of the Atlas eval: "today" is the scenario day being replayed (midnight-proof fixtures). */
public class AtlasFixedClock extends Clock {

    private volatile Instant instant = Instant.parse("2026-06-30T10:00:00Z");
    private final ZoneId zone;

    public AtlasFixedClock(ZoneId zone) {
        this.zone = zone;
    }

    void set(Instant now) {
        this.instant = now;
    }

    @Override
    public ZoneId getZone() {
        return zone;
    }

    @Override
    public Clock withZone(ZoneId zone) {
        AtlasFixedClock copy = new AtlasFixedClock(zone);
        copy.set(instant);
        return copy;
    }

    @Override
    public Instant instant() {
        return instant;
    }
}
