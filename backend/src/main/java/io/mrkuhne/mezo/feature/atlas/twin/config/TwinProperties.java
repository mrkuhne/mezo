package io.mrkuhne.mezo.feature.atlas.twin.config;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** {@code mezo.atlas.twin.*} — the digital twin read model. */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.twin")
public record TwinProperties(
    /** Nodes in a page when the client sends no limit. */
    @Min(1) int defaultPage,
    /** Most nodes one page may hold. */
    @Min(1) int maxPage,
    /** Memory items (newest source heads) shown in the twin; older ones stay reachable by id. */
    @Min(1) int memoryLimit,
    /** Days of history behind a measured baseline (its own 28-day normal by default). */
    @Min(7) int baselineDays,
    /** Days a fact's "where was it used" is read back. */
    @Min(1) int usageDays,
    /** Metric keys (MetricKey names) shown as measured baselines; an unknown name is ignored. */
    @NotNull @NotEmpty List<String> baselineMetrics
) {
}
