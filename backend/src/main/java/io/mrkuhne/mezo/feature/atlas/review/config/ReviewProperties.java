package io.mrkuhne.mezo.feature.atlas.review.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;
import org.springframework.validation.annotation.Validated;

/**
 * The period review storyboard (mezo-r36n9.420, W7), {@code mezo.atlas.review.*}. Every key is described in
 * {@code application.yml}.
 */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.review")
public record ReviewProperties(
    /** A metric joins the review only with at least this share of the period's days measured. */
    @DefaultValue("0.3") @DecimalMin("0.0") @DecimalMax("1.0") double minCoverage,
    /** ... and at least this many measured days. */
    @DefaultValue("3") @Min(1) int minDays,
    /** Window before the period that defines "his own normal". */
    @DefaultValue("28") @Min(7) int baselineDays,
    /** Standing is above / below when the period mean is this many baseline standard deviations away. */
    @DefaultValue("0.5") @DecimalMin("0.0") double standingBand,
    /** A change smaller than this many percent is "flat". */
    @DefaultValue("3.0") @DecimalMin("0.0") double flatPercent,
    /** Smallest standardised change that makes a metric a trend scene candidate. */
    @DefaultValue("0.2") @DecimalMin("0.0") double minChange,
    @DefaultValue("3") @Min(1) int maxTrends,
    /** Day scores are computed for ranges up to this many days only (the best / hardest day needs them). */
    @DefaultValue("92") @Min(7) int dayScoreMaxDays,
    /** Consecutive days with nothing logged that count as a gap. */
    @DefaultValue("3") @Min(2) int gapDays,
    /** The next period is looked at this many days ahead. */
    @DefaultValue("7") @Min(1) int upcomingDays,
    /** A review of a period that ended longer ago than this has no upcoming scene. */
    @DefaultValue("14") @Min(0) int upcomingMaxAgeDays,
    @DefaultValue("6") @Min(1) int maxRoutines,
    @DefaultValue("4") @Min(1) int maxQuotes,
    @DefaultValue("110") @Min(20) int quoteChars,
    /** A period needs this many days with data to be offered in the periods list. */
    @DefaultValue("3") @Min(1) int periodListMinDays,
    /** How far back the periods list looks, in weeks. */
    @DefaultValue("26") @Min(1) int periodListWeeks,
    @NotNull @Valid Guard guard
) {

    /** Words the narration guard refuses in a model's wording; compared lower-case as substrings. */
    public record Guard(
        /** Longest accepted narrative of one scene. */
        @DefaultValue("600") @Min(50) int maxChars,
        @NotEmpty List<String> causalTerms,
        @NotEmpty List<String> dramaTerms,
        @NotEmpty List<String> medicalTerms,
        /** A claim of a record or milestone is accepted only when the scene's own facts use the same word. */
        @NotEmpty List<String> claimTerms
    ) {
    }
}
