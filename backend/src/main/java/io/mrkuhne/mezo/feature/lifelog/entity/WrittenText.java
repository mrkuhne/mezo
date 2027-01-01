package io.mrkuhne.mezo.feature.lifelog.entity;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import java.time.Instant;
import java.time.LocalDate;

/** When the text of a period was written last. */
public record WrittenText(AiFeature feature, LocalDate periodStart, Instant writtenAt) {
}
