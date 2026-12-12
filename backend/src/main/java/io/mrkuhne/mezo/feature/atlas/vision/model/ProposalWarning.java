package io.mrkuhne.mezo.feature.atlas.vision.model;

/** A plain-language note on the proposal; {@code screen} names where the owner should go instead, when relevant. */
public record ProposalWarning(String code, String message, String screen) {
}
