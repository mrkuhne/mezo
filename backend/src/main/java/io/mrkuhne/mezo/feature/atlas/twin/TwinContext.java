package io.mrkuhne.mezo.feature.atlas.twin;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;

/** Who is asking, when, and in which language — one per request, passed to every source. */
public record TwinContext(UUID owner, Instant now, LocalDate today, ZoneId zone, String lang) {

    public boolean hu() {
        return !"en".equals(lang);
    }

    /** The text in the owner's language. */
    public String t(String hu, String en) {
        return hu() ? hu : en;
    }
}
