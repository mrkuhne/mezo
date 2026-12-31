package io.mrkuhne.mezo.feature.lifelog.context;

/** How much of a day's facts a context says; ordered from the least to the most. */
public enum Detail {
    /** What happened, one line per fact, with the start of the owner's words. */
    HEADLINE,
    /** The parts, the app's own numbers and the owner's words too. */
    FULL
}
