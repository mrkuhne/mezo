package io.mrkuhne.mezo.feature.train;

import java.util.UUID;

/**
 * Which days of a block hold a session may have changed without the gym week being re-written: a day's exercises were
 * replaced ({@code TrainService.replaceDayExercises}) or a block was thrown away ({@code MesocycleDiscardService}).
 * Published synchronously in the writing transaction. Unlike {@link GymWeekChanged} it never settles a session move:
 * the day-adjustment ledger only refreshes what it saved about the days a newer block took over (mezo-kpe9s).
 */
public record BlockDaysChanged(UUID userId) {
}
