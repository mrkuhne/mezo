package io.mrkuhne.mezo.feature.train.service;

import java.time.LocalDate;
import java.util.Set;
import java.util.UUID;

/**
 * A logged sport session was corrected, deleted or restored (mezo-r36n9.585); {@code dates} is every day it touches,
 * so a moved session names both. Kept apart from {@link SportSessionLoggedEvent}: a correction is not a new training
 * and must not fire the ha–akkor triggers again.
 */
public record SportSessionChangedEvent(UUID userId, Set<LocalDate> dates) {
}
