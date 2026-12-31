package io.mrkuhne.mezo.feature.lifelog.ai;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import org.springframework.http.HttpStatus;

/** How an AI feature stays true when the owner logs, edits or deletes something later (spec §5.5). */
public sealed interface FreshnessPolicy {

    /** What {@link AiFeature} does with a text nobody will read a second time: nothing. */
    record Live() implements FreshnessPolicy { }

    /** A stored text that is written again when a fact it watches changed, for {@code days} days after its period. */
    record Rewrite(int days, Trigger trigger) implements FreshnessPolicy { }

    /** Frozen on purpose: what was sent, promised or accepted must not move. */
    record Snapshot(String reason) implements FreshnessPolicy {
        public Snapshot {
            reason = required(reason);
        }
    }

    /** Worked out from the whole window at every run. */
    record Recomputed() implements FreshnessPolicy { }

    /** Made when the owner asks, and not kept as the truth. */
    record OnDemand() implements FreshnessPolicy { }

    /** Reads one photo, text or number it is handed; it gets nothing of the owner's life, and says why. */
    record Extraction(String reason) implements FreshnessPolicy {
        public Extraction {
            reason = required(reason);
        }
    }

    /** What notices that a stored text is old. */
    enum Trigger {
        /** The page that shows it. */
        ON_READ,
        /** {@code FreshnessRunner}, a few minutes after the change. */
        BACKGROUND,
        /** The feature's own job, which has a duty of its own at the same time (the forget lock, the meal's save). */
        OWN_JOB
    }

    private static String required(String reason) {
        if (reason == null || reason.isBlank()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("LIFELOG_REASON_MISSING").build(),
                HttpStatus.INTERNAL_SERVER_ERROR);
        }
        return reason.strip();
    }
}
