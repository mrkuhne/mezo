package io.mrkuhne.mezo.feature.lifelog.ai;

/** A helper call made on behalf of another one: it is billed to the caller, with the caller's operation marked. */
public enum DerivedOperation {
    /** The finished text read once more against its own input. */
    SECOND_LOOK("+second_look"),
    /** The memories looked up for the caller's prompt. */
    MEMORY("_memory"),
    /** The memories the caller's model asked for itself. */
    MEMORY_READ("_memory_read");

    private final String suffix;

    DerivedOperation(String suffix) {
        this.suffix = suffix;
    }

    /** An operation of its own when the caller has none: {@code second_look}. */
    public String of(String operation) {
        return operation == null || operation.isBlank() ? suffix.substring(1) : operation + suffix;
    }
}
