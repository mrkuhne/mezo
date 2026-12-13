package io.mrkuhne.mezo.feature.atlas.interaction.config;

import jakarta.validation.constraints.Min;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;
import org.springframework.validation.annotation.Validated;

/** Interaction contexts (mezo-r36n9.420, W7), {@code mezo.atlas.interaction.*}; every key is described in {@code application.yml}. */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.interaction")
public record InteractionProperties(
    /** How long a stored interaction can be picked up by a chat turn or read again. */
    @DefaultValue("1440") @Min(1) int ttlMinutes,
    /** The period a metric or routine interaction looks at when the origin names none (days ending today). */
    @DefaultValue("14") @Min(2) int defaultDays,
    /** The most characters of guidance a turn receives. */
    @DefaultValue("1500") @Min(200) int maxGuidanceChars
) {
}
