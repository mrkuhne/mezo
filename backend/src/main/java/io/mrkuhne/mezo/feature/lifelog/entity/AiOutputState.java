package io.mrkuhne.mezo.feature.lifelog.entity;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

/** One row of {@link AiOutputStateEntity} as it stood when it was read. */
public record AiOutputState(UUID id, UUID owner, AiFeature feature, LocalDate periodStart, String fingerprint,
                            String form, Instant changedAt, LocalDate triedOn, int tries, int failures, Instant writtenAt) {
}
