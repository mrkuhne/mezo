package io.mrkuhne.mezo.feature.companion.memory.dto;

/** Atlas 5.1: the verdict of one memory health check. RED is what raises the alert outside the cluster. */
public enum MemoryHealthStatus {
    GREEN, YELLOW, RED;

    public String key() {
        return name().toLowerCase(java.util.Locale.ROOT);
    }
}
