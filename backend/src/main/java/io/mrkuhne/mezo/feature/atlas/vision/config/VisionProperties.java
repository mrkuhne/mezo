package io.mrkuhne.mezo.feature.atlas.vision.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * Vision keys of Atlas Intelligence (mezo-r36n9.420, W6, {@code mezo.atlas.vision.*}): the import proposal limits and
 * the still-frame movement analysis limits. Every key is commented in {@code application.yml}.
 */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.vision")
public record VisionProperties(
    @NotNull @Valid ImportConfig importConfig,
    @NotNull @Valid Movement movement
) {

    /** Upload limits and the proposal lifetime. */
    public record ImportConfig(
        @Min(1) long maxImageBytes,
        @Min(1) long maxSheetBytes,
        @Min(1) long maxPdfBytes,
        @NotEmpty List<String> allowedMimeTypes,
        @Min(1) int ttlDays,
        @Min(1) int maxFields,
        @DecimalMin("0.0") double duplicateToleranceKg
    ) {
    }

    /** Still-frame movement analysis limits. */
    public record Movement(
        @Min(1) int minFrames,
        @Min(1) int maxFrames,
        @Min(1) long maxFrameBytes,
        @Min(1) int dailyCap,
        @Min(1) int maxObservations,
        @NotEmpty List<String> bannedTerms
    ) {
    }
}
