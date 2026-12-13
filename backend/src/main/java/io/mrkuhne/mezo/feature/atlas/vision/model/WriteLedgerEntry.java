package io.mrkuhne.mezo.feature.atlas.vision.model;

import java.time.LocalDate;
import java.util.UUID;

/** A domain row a confirm created: what undo must find unchanged to take it back. */
public record WriteLedgerEntry(String fieldId, UUID recordId, LocalDate date, double value, String outcome) {
}
