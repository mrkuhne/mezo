package io.mrkuhne.mezo.feature.atlas.core.config;

/** CHEAP goes through {@code CompanionLlm.complete}, SMART through {@code completeSmart}; the model ids stay in the companion config. */
public enum AtlasTier {
    CHEAP,
    SMART
}
