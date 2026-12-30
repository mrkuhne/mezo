package io.mrkuhne.mezo.feature.lifelog.fact;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/** One line of what holds for longer than a day, already in the words the model reads. */
public record StandingFact(StandingType type, UUID sourceId, String headline, String detail) {

    public StandingFact {
        if (type == null || headline == null || headline.isBlank()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("LIFELOG_FACT_INCOMPLETE").build(),
                HttpStatus.INTERNAL_SERVER_ERROR);
        }
        detail = detail == null ? "" : detail.strip();
    }

    public static StandingFact of(StandingType type, UUID sourceId, String headline) {
        return new StandingFact(type, sourceId, headline, "");
    }
}
