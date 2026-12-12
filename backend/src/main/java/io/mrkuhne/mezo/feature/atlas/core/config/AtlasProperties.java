package io.mrkuhne.mezo.feature.atlas.core.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * The core keys of Atlas Intelligence (mezo-r36n9.420, {@code mezo.atlas.*}). Every later capability owns its own
 * {@code <Capability>Properties} record under {@code mezo.atlas.<capability>}; nothing but the keys below lives here.
 */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas")
public record AtlasProperties(
    @NotNull @Valid Routing routing,
    @NotNull @Valid Inference inference,
    @NotNull @Valid Uncertainty uncertainty,
    @NotNull @Valid Blocks blocks,
    @NotNull @Valid Events events
) {

    /** Task class to model tier; a class left out runs on {@link AtlasTier#CHEAP}. */
    public record Routing(@NotNull Map<AtlasTaskClass, AtlasTier> tiers) {
        public AtlasTier tierOf(AtlasTaskClass taskClass) {
            AtlasTier tier = tiers.get(taskClass);
            return tier != null ? tier : AtlasTier.CHEAP;
        }
    }

    /** Structured model answers. */
    public record Inference(
        /** Repair laps after a malformed or invalid structured answer. */
        @Min(0) int maxRepairAttempts,
        /** A longer raw answer is rejected unparsed. */
        @Min(1) int maxResponseChars
    ) {
    }

    /** Thresholds of the server-computed uncertainty level. */
    public record Uncertainty(
        @Min(1) int minSample,
        @DecimalMin("0.0") @DecimalMax("1.0") double lowCoverage,
        @Min(1) int solidSample,
        @DecimalMin("0.0") @DecimalMax("1.0") double solidCoverage
    ) {
    }

    /** Typed blocks. */
    public record Blocks(@Min(1) int maxPerResponse, @Min(1) int maxTextChars) {
    }

    /** The semantic event log. */
    public record Events(@Min(1) int maxPage) {
    }
}
