package io.mrkuhne.mezo.feature.lifelog.fact;

/** Whether a fact happened, is only planned, or was left out on purpose. A plan is never told as history. */
public enum FactStatus {
    DONE, PLANNED, SKIPPED
}
