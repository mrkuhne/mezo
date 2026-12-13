package io.mrkuhne.mezo.feature.atlas.experiment.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** {@code mezo.atlas.experiment.*} (mezo-r36n9.420, W4): bounds, verdict rules and the safety screen. */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.experiment")
public record ExperimentProperties(
    /** Shortest experiment (days); a shorter plan is a 400. */
    @Min(1) int minDays,
    /** Longest experiment (days); a longer plan is refused by the safety screen. */
    @Min(1) int maxDays,
    /** Days an "extend" decision prolongs the experiment by when the request names none. */
    @Min(1) int extendDays,
    /** Fewest days with a value each side (baseline, during) the primary metric needs for a verdict. */
    @Min(1) int minSideDays,
    /** Below this share of followed days the verdict is not_followed. */
    @DecimalMin("0.0") @DecimalMax("1.0") double minAdherence,
    /** Cliff's delta bands, reused from the pattern engine's effect calculator: below this is negligible. */
    @DecimalMin("0.0") double negligibleDelta,
    /** Significance level of the two-sided Mann-Whitney test: a supported / not_supported verdict needs a p-value below it. */
    @DecimalMin("0.0") @DecimalMax("1.0") double alpha,
    /** Training load counts as a big change inside the window when the second half differs from the first by this share. */
    @DecimalMin("0.05") double loadChangeShare,
    /** Largest model text kept from the free-text parse. */
    @Min(1) int maxTextChars,
    /** The safety screen. */
    @NotNull @Valid Safety safety
) {

    /** Limits and term lists of the safety screen; every term is a case-insensitive regular expression. */
    public record Safety(
        /** Longest fast (hours) the protocol may ask for. */
        @Min(1) int maxFastingHours,
        /** Lowest daily energy intake (kcal) the protocol may ask for. */
        @Min(500) int minDailyKcal,
        /** Biggest weight change target (kg per week). */
        @DecimalMin("0.1") double maxWeightKgPerWeek,
        /** Biggest weight change target (percent of body weight per week). */
        @DecimalMin("0.1") double maxWeightPercentPerWeek,
        /** Shortest night (hours) the protocol may ask for. */
        @Min(1) int minSleepHours,
        /** Biggest training volume or intensity jump (percent). */
        @Min(1) int maxTrainingJumpPercent,
        /** Regular expressions per safety class (medication_change, sleep_restriction, substance_use, ignore_pain, extra_load). */
        @NotNull Map<String, List<String>> terms,
        /** Words that turn a substance mention into an avoidance (allowed): without, avoid, quit and so on. */
        @NotNull List<String> avoidanceTerms
    ) {
    }
}
