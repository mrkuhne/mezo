package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import org.springframework.http.HttpStatus;

/** The card errors: codes are message keys ({@code messages_*.properties}). */
public final class ChatActionErrors {

    public static final String CHANGED = "CHAT_ACTION_CHANGED";
    public static final String UNDO_EXPIRED = "CHAT_ACTION_UNDO_EXPIRED";
    public static final String DAY_PASSED = "CHAT_ACTION_DAY_PASSED";

    private ChatActionErrors() {
    }

    /** A field the card cannot do without is missing or out of range. */
    public static SystemRuntimeErrorException field(String field) {
        return new SystemRuntimeErrorException(SystemMessage.field("VALIDATION_INVALID_VALUE", field).build(),
            HttpStatus.BAD_REQUEST);
    }

    /** The world moved on: the card expires with this message. */
    public static SystemRuntimeErrorException stale(String code) {
        return new SystemRuntimeErrorException(SystemMessage.error(code).build(), HttpStatus.CONFLICT);
    }

    public static SystemRuntimeErrorException changed() {
        return stale(CHANGED);
    }

    /** The card cannot be drafted right now (a switched-off or failing dependency). */
    public static SystemRuntimeErrorException unavailable() {
        return new SystemRuntimeErrorException(SystemMessage.error("CHAT_ACTION_UNAVAILABLE").build(),
            HttpStatus.SERVICE_UNAVAILABLE);
    }

    public static SystemRuntimeErrorException notFound() {
        return new SystemRuntimeErrorException(SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
    }
}
