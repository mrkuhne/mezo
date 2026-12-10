package io.mrkuhne.mezo.feature.character.config;

import io.mrkuhne.mezo.feature.proactive.service.DailyMetricReader;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * The Szakértők daily job and its result rule (mezo-r36n9.362): when the job runs, and how far apart the „Igen” and
 * „Nem” day means must be before the result calls them different, per measured value.
 */
@Validated
@ConfigurationProperties(prefix = "mezo.character.szakertok")
public record SzakertokProperties(
        @NotBlank String cron,
        @NotBlank String zone,
        /** A measured value is proposed only when it has data on at least this many of the last 14 days. */
        @Min(1) int minCoveredDays,
        @NotNull @Valid Epsilon epsilon) {

    /** Means closer than this count as „ugyanaz”: hours for sleep, points of the 1–10 scales for the others. */
    public record Epsilon(@NotNull BigDecimal sleepAvg, @NotNull BigDecimal sleepQuality, @NotNull BigDecimal energy) {}

    public BigDecimal epsilonFor(String metric) {
        return switch (metric) {
            case DailyMetricReader.SLEEP_AVG -> epsilon.sleepAvg();
            case DailyMetricReader.SLEEP_QUALITY -> epsilon.sleepQuality();
            default -> epsilon.energy();
        };
    }
}
