package io.mrkuhne.mezo.feature.atlas.agent.config;

import jakarta.validation.constraints.Min;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** Multi-step agent plans (mezo-r36n9.420, {@code mezo.atlas.agent.*}). */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.agent")
public record AgentPlanProperties(
    /** A plan has at least this many steps; one write keeps its own card. */
    @Min(2) int minSteps,
    /** ... and at most this many. */
    @Min(2) int maxSteps,
    /** Longest plan title kept. */
    @Min(10) int maxTitleChars
) {
}
