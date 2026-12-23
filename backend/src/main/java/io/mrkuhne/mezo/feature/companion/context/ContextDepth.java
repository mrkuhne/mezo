package io.mrkuhne.mezo.feature.companion.context;

/** Atlas 4.1 (mezo-r36n9.485.12): how much of the past one question gets. */
public enum ContextDepth {
    /** Small talk: no memory is looked up. */
    NONE,
    /** One thing is asked: the most relevant memories, the best ones whole. */
    NORMAL,
    /** A broad question, one about the past, or the deep mode: the recall's own cap. */
    WIDE
}
