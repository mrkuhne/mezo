package io.mrkuhne.mezo.feature.lifelog.config;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * How eagerly a stored text follows a late log (mezo-r36n9.585). How far back is each feature's own rule in
 * {@link io.mrkuhne.mezo.feature.lifelog.ai.AiFeature}.
 *
 * @param debounce       how long nothing may change before the text is written again
 * @param rewritesPerDay the most background rewrites an owner's texts get on one day
 */
@Validated
@ConfigurationProperties(prefix = "mezo.lifelog.freshness")
public record FreshnessProperties(@NotNull Duration debounce, @Min(0) int rewritesPerDay) {
}
