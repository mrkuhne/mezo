package io.mrkuhne.mezo.feature.chataction.entity;

import java.util.Locale;

public enum ChatActionStatus {
    PENDING, DONE, UNDONE, DISMISSED, SUPERSEDED, EXPIRED;

    public String wire() {
        return name().toLowerCase(Locale.ROOT);
    }

    public static ChatActionStatus of(String wire) {
        return valueOf(wire.toUpperCase(Locale.ROOT));
    }
}
