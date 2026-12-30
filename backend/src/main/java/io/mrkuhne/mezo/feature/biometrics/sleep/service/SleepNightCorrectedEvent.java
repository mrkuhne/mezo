package io.mrkuhne.mezo.feature.biometrics.sleep.service;

import java.time.LocalDate;
import java.util.UUID;

/**
 * Today's night was already stored and the wearable sent a meaningfully different length for it (mezo-r36n9.595): a
 * ring's app writes the same night in several versions, and the first can be hours off. What was said about the first
 * version is no longer true. Never published for an earlier night or for a difference of a few minutes.
 */
public record SleepNightCorrectedEvent(UUID userId, LocalDate date) {
}
