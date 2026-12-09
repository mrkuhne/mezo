package io.mrkuhne.mezo.feature.companion.llm;

import java.util.function.Supplier;

/**
 * The chat's answer mode (mezo-r36n9.18, Boop "Az egy AI" slice 1): bound to the thread of one chat turn and read
 * by {@link LlmModelRouter} and the conversation planner. A budget-degraded account still gets the cheap model.
 *
 * <ul>
 *   <li>{@link #ADAPTIVE} — today's behaviour: the tier's model and reasoning level, every look-up round;</li>
 *   <li>{@link #THINKING} — smart model at the highest reasoning level ({@code xhigh});</li>
 *   <li>{@link #FAST} — the cheap model at {@code low} reasoning, at most one look-up round, no follow-ups.</li>
 * </ul>
 */
public enum AnswerMode {
    ADAPTIVE, THINKING, FAST;

    private static final ThreadLocal<AnswerMode> CURRENT = new ThreadLocal<>();

    /** The wire value ({@code adaptive | thinking | fast}). */
    public String wire() {
        return name().toLowerCase(java.util.Locale.ROOT);
    }

    /** Absent or unknown = {@link #ADAPTIVE}. */
    public static AnswerMode ofWire(String value) {
        if (value == null) {
            return ADAPTIVE;
        }
        for (AnswerMode mode : values()) {
            if (mode.wire().equals(value)) {
                return mode;
            }
        }
        return ADAPTIVE;
    }

    /** The mode of the turn running on this thread — {@link #ADAPTIVE} outside a chat turn. */
    public static AnswerMode current() {
        AnswerMode mode = CURRENT.get();
        return mode != null ? mode : ADAPTIVE;
    }

    /** Runs {@code body} with this mode bound to the thread, restoring the previous binding (even on failure). */
    public <T> T bind(Supplier<T> body) {
        AnswerMode previous = CURRENT.get();
        CURRENT.set(this);
        try {
            return body.get();
        } finally {
            if (previous != null) {
                CURRENT.set(previous);
            } else {
                CURRENT.remove();
            }
        }
    }
}
