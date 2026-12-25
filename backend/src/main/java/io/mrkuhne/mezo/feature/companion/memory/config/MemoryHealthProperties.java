package io.mrkuhne.mezo.feature.companion.memory.config;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Atlas 5.1 (mezo-r36n9.485.16, switch {@code memory-health}): the memory health check. Its own block, not a field of
 * the positional {@link AtlasMemoryProperties}; the schedule is {@code mezo.companion.memory-health.cron}.
 *
 * @param enabled                  off = no check, no row, no metric, the status endpoint answers 404
 * @param token                    what the watcher outside the cluster sends; blank closes the status endpoint
 * @param measuredEmbeddingVersion the vector generation the forget and decision thresholds were measured on (4.5)
 * @param retention                how long a stored check is kept
 */
@ConfigurationProperties("mezo.companion.memory-health")
public record MemoryHealthProperties(
        @DefaultValue("false") boolean enabled,
        @DefaultValue("") String token,
        @DefaultValue("openai-text-embedding-3-small-768-v1") String measuredEmbeddingVersion,
        @DefaultValue("90d") Duration retention) {

    public static final String ENABLED = "mezo.companion.memory-health.enabled";
}
