package io.mrkuhne.mezo.feature.atlas.vision.model;

/** A duplicate finding: {@code same_source} (the whole file) or {@code same_value} (one field). */
public record ProposalDuplicate(String kind, String fieldId, String evidenceId, String message) {
}
