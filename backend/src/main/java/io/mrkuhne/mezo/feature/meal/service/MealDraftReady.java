package io.mrkuhne.mezo.feature.meal.service;

import java.util.UUID;

/** A background draft finished (mezo-r36n9.303) — the push adapter tells the owner's phone. */
public record MealDraftReady(UUID owner, UUID jobId, String slot, int items, int kcal) {
}
