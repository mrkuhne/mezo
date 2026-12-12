package io.mrkuhne.mezo.feature.atlas.living.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.time.LocalTime;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;
import org.springframework.validation.annotation.Validated;

/**
 * The thresholds of the living state ({@code mezo.atlas.living.*}, mezo-r36n9.420 W2). Every key is documented in
 * {@code application.yml}. Pure configuration: nothing here is stored per owner.
 */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.living")
public record LivingProperties(
    @NotNull @Valid @DefaultValue Boundaries boundaries,
    @NotNull @Valid @DefaultValue Workout workout,
    @NotNull @Valid @DefaultValue Checkin checkin,
    @NotNull @Valid @DefaultValue Energy energy,
    @NotNull @Valid @DefaultValue Missing missing
) {

    /** Local clock boundaries; each list must ascend inside the day. */
    public record Boundaries(
        /** timeOfDay: early_morning starts here (the night runs from {@code night} to this). */
        @DefaultValue("04:00") @NotNull LocalTime earlyMorning,
        @DefaultValue("07:00") @NotNull LocalTime morning,
        @DefaultValue("11:00") @NotNull LocalTime midday,
        @DefaultValue("14:00") @NotNull LocalTime afternoon,
        @DefaultValue("18:00") @NotNull LocalTime evening,
        @DefaultValue("21:00") @NotNull LocalTime lateEvening,
        @DefaultValue("23:00") @NotNull LocalTime night,
        /** dayPhase: rise starts here, day and wind_down follow (the client's 04-10, 10-18, 18-04 rule). */
        @DefaultValue("04:00") @NotNull LocalTime riseFrom,
        @DefaultValue("10:00") @NotNull LocalTime dayFrom,
        @DefaultValue("18:00") @NotNull LocalTime windDownFrom
    ) {
        @AssertTrue(message = "the time-of-day boundaries must ascend within the day")
        public boolean isTimeOfDayAscending() {
            return earlyMorning.isBefore(morning) && morning.isBefore(midday) && midday.isBefore(afternoon)
                && afternoon.isBefore(evening) && evening.isBefore(lateEvening) && lateEvening.isBefore(night);
        }

        @AssertTrue(message = "the day-phase boundaries must ascend within the day")
        public boolean isDayPhaseAscending() {
            return riseFrom.isBefore(dayFrom) && dayFrom.isBefore(windDownFrom);
        }
    }

    /** Workout windows around now. */
    public record Workout(
        /** A planned window that starts within this many minutes makes the day pre_workout / workout_soon. */
        @DefaultValue("90") @Min(1) @Max(600) int leadMinutes,
        /** After a finished window the day stays post_workout / workout_done for this many minutes. */
        @DefaultValue("180") @Min(0) @Max(1440) int postMinutes,
        /** Length of a window that carries no end time. */
        @DefaultValue("60") @Min(1) @Max(600) int defaultMinutes
    ) {
    }

    /** Check-in slots. */
    public record Checkin(
        /** A slot is due from its time until this many minutes later, when it is still not done. */
        @DefaultValue("120") @Min(1) @Max(720) int dueWindowMinutes
    ) {
    }

    /** Energy against the owner's own baseline. */
    public record Energy(
        /** Days of check-ins before the day that make the baseline. */
        @DefaultValue("28") @Min(7) @Max(120) int baselineDays,
        /** Fewest days with a value for the baseline to count. */
        @DefaultValue("5") @Min(2) @Max(60) int minBaselineDays,
        /** z at or above this is high energy. */
        @DefaultValue("0.5") @DecimalMin("0.0") @DecimalMax("5.0") double highZ,
        /** z at or below minus this is low energy. */
        @DefaultValue("0.5") @DecimalMin("0.0") @DecimalMax("5.0") double lowZ
    ) {
    }

    /** When an absent signal counts as missing today. */
    public record Missing(
        /** The night that ended today is missing from this time on. */
        @DefaultValue("09:00") @NotNull LocalTime sleepAfter,
        /** No meal logged is missing from this time on. */
        @DefaultValue("14:00") @NotNull LocalTime mealsAfter
    ) {
    }
}
