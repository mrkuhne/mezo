package io.mrkuhne.mezo.feature.meal.service;

import java.time.LocalDate;
import java.util.UUID;

/**
 * A logged meal was deleted (mezo-r36n9.585): what the day holds changed. Kept apart from {@link MealSavedEvent}, whose
 * listener asks the coach about the meal.
 */
public record MealDeletedEvent(UUID userId, LocalDate date) {
}
