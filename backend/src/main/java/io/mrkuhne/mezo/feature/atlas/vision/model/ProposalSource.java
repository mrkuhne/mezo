package io.mrkuhne.mezo.feature.atlas.vision.model;

import java.time.Instant;

/** Where an import came from. The bytes are never stored, only this description. */
public record ProposalSource(String fileName, String mimeType, long sizeBytes, String sha256, Instant uploadedAt) {
}
