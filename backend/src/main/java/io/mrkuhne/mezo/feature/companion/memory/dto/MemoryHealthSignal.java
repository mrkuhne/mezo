package io.mrkuhne.mezo.feature.companion.memory.dto;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): what the memory health check looks at. A RED signal is a fault that loses or hides
 * memories and raises the alert; a YELLOW one is a quality drift the morning report shows; INFO never changes the
 * verdict. What each one means and what to do about it: {@code docs/infrastructure/runbook.md} §Memory health.
 */
public enum MemoryHealthSignal {
    /** The real embedding provider did not answer the canary in two checks in a row. */
    EMBED_CANARY("embed_canary", MemoryHealthStatus.RED),
    /** Real embedding calls failed and none has succeeded since. */
    EMBED_ERRORS("embed_errors", MemoryHealthStatus.RED),
    /** An active memory has no ready vector of the served generation: it cannot be found by meaning. */
    VECTORS_MISSING("vectors_missing", MemoryHealthStatus.RED),
    /** A chat turn or a daily summary never became a memory, although a nightly self-heal has passed. */
    WRITES_LOST("writes_lost", MemoryHealthStatus.RED),
    /** A durable after-turn job was given up, or waits longer than its whole retry ladder. */
    JOBS_DEAD("jobs_dead", MemoryHealthStatus.RED),
    /** The nightly synthesis left no trace for two nights. */
    BACKGROUND_SILENT("background_silent", MemoryHealthStatus.RED),
    /** The served vector generation is not the one the thresholds were measured on. */
    GENERATION_MISMATCH("generation_mismatch", MemoryHealthStatus.RED),
    /** Too many recalls lost one of their retrievers. */
    RETRIEVAL_PARTIAL("retrieval_partial", MemoryHealthStatus.YELLOW),
    /** A chat recall failed and the answer went with the facts only. */
    RETRIEVAL_FALLBACK("retrieval_fallback", MemoryHealthStatus.YELLOW),
    /** The question's embedding after a pause is slower than the goal. */
    RECALL_EMBED_SLOW("recall_embed_slow", MemoryHealthStatus.YELLOW),
    /** Answers use too few of the memories they are shown. The value is the share, always reported. */
    USED_SHARE("used_share", MemoryHealthStatus.YELLOW),
    /** The check of which memories an answer used fails too often. */
    ATTRIBUTION_FAILED("attribution_failed", MemoryHealthStatus.YELLOW),
    /** Memories wait for their sensitivity label. */
    UNLABELLED("unlabelled", MemoryHealthStatus.YELLOW),
    /** A conversation reached the size where compaction (slice 4.3) is due. */
    LONG_CONVERSATION("long_conversation", MemoryHealthStatus.YELLOW),
    /** Days since the last chat question. Never an alert: quiet is not dead. */
    QUIET("quiet", null);

    private final String key;
    private final MemoryHealthStatus level;

    MemoryHealthSignal(String key, MemoryHealthStatus level) {
        this.key = key;
        this.level = level;
    }

    public String key() {
        return key;
    }

    /** The verdict this signal raises when it fires; {@code null} for a signal that only informs. */
    public MemoryHealthStatus level() {
        return level;
    }
}
