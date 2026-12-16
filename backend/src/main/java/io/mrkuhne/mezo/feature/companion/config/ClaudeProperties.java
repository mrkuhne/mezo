package io.mrkuhne.mezo.feature.companion.config;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** Claude-specific request settings, separate from the provider-neutral model tiers. */
@Validated
@ConfigurationProperties(prefix = "mezo.companion.claude")
public record ClaudeProperties(
    /** Maximum tokens in one generated answer. */
    @Min(256) @Max(128000) int maxOutputTokens,
    /** Cache the stable system and tool definitions. */
    boolean promptCacheEnabled,
    /** Maximum time for one request unless the feature has a longer override. */
    @NotNull Duration requestTimeout
) {}
