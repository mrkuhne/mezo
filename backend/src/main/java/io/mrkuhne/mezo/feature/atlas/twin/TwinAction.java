package io.mrkuhne.mezo.feature.atlas.twin;

import java.util.Arrays;
import java.util.Optional;

/** What the owner can do to a node. The wire value is what {@code allowedActions} lists. */
public enum TwinAction {
    CONFIRM("confirm"),
    REJECT("reject"),
    CORRECT("correct"),
    DELETE("delete");

    private final String wire;

    TwinAction(String wire) {
        this.wire = wire;
    }

    public String wire() {
        return wire;
    }

    public static Optional<TwinAction> ofWire(String wire) {
        return Arrays.stream(values()).filter(a -> a.wire.equals(wire)).findFirst();
    }
}
