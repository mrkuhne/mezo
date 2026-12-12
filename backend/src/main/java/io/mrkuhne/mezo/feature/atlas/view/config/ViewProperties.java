package io.mrkuhne.mezo.feature.atlas.view.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** Keys of the typed-answer capability ({@code mezo.atlas.view.*}, mezo-r36n9.420). */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.view")
public record ViewProperties(
    /** Most block requests one show_view call may carry. */
    @Min(1) int maxBlocksPerCall,
    /** Most metrics in a metric_group or a data_table. */
    @Min(1) int maxMetricsPerBlock,
    /** Days before a period that make up the owner's own baseline. */
    @Min(7) int baselineDays,
    @NotNull @Valid Periods periods,
    @NotNull @Valid Terms terms
) {

    /** Default and maximum period lengths, in days. */
    public record Periods(
        @Min(1) int defaultMetricDays,
        @Min(1) int maxMetricDays,
        @Min(1) int defaultSeriesDays,
        @Min(1) int maxSeriesDays,
        @Min(1) int defaultDistributionDays,
        @Min(1) int maxDistributionDays,
        @Min(1) int defaultRelationshipDays,
        @Min(1) int maxRelationshipDays,
        @Min(1) int defaultTimelineDays,
        @Min(1) int maxTimelineDays,
        @Min(1) int defaultRoutineDays,
        @Min(1) int maxRoutineDays,
        @Min(1) int maxTableDays,
        @Min(1) int maxComparisonDays
    ) {
    }

    /** Wording a model-written text may not use (matched case-insensitively as a substring). */
    public record Terms(
        @NotNull List<String> causal,
        @NotNull List<String> medication,
        @NotNull List<String> diagnosis
    ) {
    }
}
