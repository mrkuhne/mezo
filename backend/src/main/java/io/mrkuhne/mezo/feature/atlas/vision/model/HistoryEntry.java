package io.mrkuhne.mezo.feature.atlas.vision.model;

import java.time.Instant;

/** One status change of a proposal. */
public record HistoryEntry(String status, Instant at) {
}
