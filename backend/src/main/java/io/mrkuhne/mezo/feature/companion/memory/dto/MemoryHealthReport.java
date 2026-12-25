package io.mrkuhne.mezo.feature.companion.memory.dto;

import java.time.Instant;
import java.util.List;

/** Atlas 5.1: one stored health check. {@code fallbacks}: chat recalls since the previous check that fell back. */
public record MemoryHealthReport(Instant checkedAt, MemoryHealthStatus status, boolean canaryOk, Integer canaryMs,
        int fallbacks, List<MemoryHealthFinding> findings) {

    /** The keys of the fired signals of one level, in catalogue order. */
    public List<String> fired(MemoryHealthStatus level) {
        return findings.stream()
                .filter(f -> f.fired() && f.signal().level() == level)
                .map(f -> f.signal().key())
                .toList();
    }
}
