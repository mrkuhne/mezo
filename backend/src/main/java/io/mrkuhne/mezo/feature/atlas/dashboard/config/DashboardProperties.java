package io.mrkuhne.mezo.feature.atlas.dashboard.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;
import org.springframework.validation.annotation.Validated;

/** The thresholds of the dashboard decision ({@code mezo.atlas.dashboard.*}, mezo-r36n9.420 W2). */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.dashboard")
public record DashboardProperties(
    @NotNull @Valid @DefaultValue Routine routine,
    @NotNull @Valid @DefaultValue Events events
) {

    /** The routine here is the evening day close (Napzárás). */
    public record Routine(
        /** A streak of exactly this many consecutive closed days (ending today or yesterday) is a milestone. */
        @DefaultValue({"3", "7", "14", "30", "60", "100"}) @NotEmpty List<@Min(2) Integer> streakMilestones
    ) {
    }

    /** Unseen events that highlight the learning module. */
    public record Events(
        /** An event this many days old or newer, still unseen, counts. */
        @DefaultValue("7") @Min(1) int windowDays
    ) {
    }
}
