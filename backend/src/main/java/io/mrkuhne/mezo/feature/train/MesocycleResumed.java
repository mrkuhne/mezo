package io.mrkuhne.mezo.feature.train;

import java.util.UUID;

/** A paused run was resumed (mezo-r36n9.288.28, spec 2026-12-08 §6.1); published inside the transaction that did it. */
public record MesocycleResumed(UUID userId, UUID mesocycleId) {
}
