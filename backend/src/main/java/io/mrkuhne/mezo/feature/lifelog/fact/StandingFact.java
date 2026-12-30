package io.mrkuhne.mezo.feature.lifelog.fact;

import java.util.UUID;

/** One line of what holds for longer than a day, already in the words the model reads. */
public record StandingFact(StandingType type, UUID sourceId, String headline, String detail) {

    public StandingFact {
        if (type == null || headline == null || headline.isBlank()) {
            throw new IllegalArgumentException("a standing fact needs a type and a headline");
        }
        detail = detail == null ? "" : detail.strip();
    }

    public static StandingFact of(StandingType type, UUID sourceId, String headline) {
        return new StandingFact(type, sourceId, headline, "");
    }
}
