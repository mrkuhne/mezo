package io.mrkuhne.mezo.feature.atlas.core.turn;

import java.util.Optional;
import java.util.UUID;

/**
 * A capability's say in one chat turn: a short Hungarian paragraph for the turn's volatile context (never the
 * cached system prompt), or nothing. Implementations must be cheap — no model call, no wide read — and must never
 * throw for odd input; whatever they return is guidance for the answering model, not text for the owner.
 */
public interface AtlasTurnGuidance {

    Optional<String> guidance(UUID owner, String userMessage);

    /** Lower comes first; safety guidance uses a negative value so it leads. */
    default int order() {
        return 0;
    }
}
