package io.mrkuhne.mezo.feature.lifelog.config;

import jakarta.validation.constraints.NotBlank;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** The zone the owner's days are counted in: the same {@code mezo.wearable.zone} the ingestion uses. */
@Validated
@ConfigurationProperties(prefix = "mezo.wearable")
public record OwnerZoneProperties(@NotBlank String zone) {
}
