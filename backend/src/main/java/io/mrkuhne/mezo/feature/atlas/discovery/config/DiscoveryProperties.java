package io.mrkuhne.mezo.feature.atlas.discovery.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** {@code mezo.atlas.discovery.*} (mezo-r36n9.420, W4): thresholds of the Discoveries 2.0 statistics. */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.discovery")
public record DiscoveryProperties(
    /** False discovery rate of the Benjamini-Hochberg correction. */
    @DecimalMin("0.001") @DecimalMax("0.5") double fdrQ,
    /** Confidence level of the correlation interval. */
    @DecimalMin("0.5") @DecimalMax("0.999") double intervalLevel,
    /** Below this absolute effect the pair is not a discovery at all. */
    @DecimalMin("0.0") @DecimalMax("1.0") double minAbsEffect,
    /** |r| bands: below negligible = negligible, below small = small, below medium = medium, else large. */
    @NotNull @Valid Magnitude magnitude,
    /** A confounder weakens the pair when the partial value is this share smaller in absolute terms (or flips sign). */
    @DecimalMin("0.05") @DecimalMax("0.95") double weakenShare,
    /** Candidate third variables per metric domain (sleep, train, fuel, body, mind, other): metric wire keys or the markers recovery_days, alcohol_days, caffeine_days. */
    @NotNull Map<String, List<String>> confounders,
    /** Same-domain pairs that are true by definition ("a|b", wire keys, unordered); never listed. */
    @NotNull List<String> trivialPairs,
    /** How many days "not now" hides a discovery. */
    @Min(1) int snoozeDays,
    /** Most pattern rows scanned per read. */
    @Min(1) int maxScanned,
    /** Words a model-written statement may not contain (causal language), lower case, matched as substrings. */
    @NotNull List<String> causalTerms,
    /** The model rewording (only with the narration switch on) and its cache. */
    @NotNull @Valid Narration narration
) {

    /** |r| bands of the Pearson magnitude. */
    public record Magnitude(
        @DecimalMin("0.0") double negligible,
        @DecimalMin("0.0") double small,
        @DecimalMin("0.0") double medium
    ) {
    }

    /** Model wording. */
    public record Narration(
        /** Longest accepted reworded statement. */
        @Min(40) int maxChars,
        /** Reworded statements kept in memory (per pattern, fact sheet and language). */
        @Min(1) int cacheSize
    ) {
    }
}
