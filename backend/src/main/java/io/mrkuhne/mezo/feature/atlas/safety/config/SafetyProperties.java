package io.mrkuhne.mezo.feature.atlas.safety.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** The health guard's limits and the concern term lists (mezo-r36n9.420, {@code mezo.atlas.safety.*}). */
@Validated
@ConfigurationProperties(prefix = "mezo.atlas.safety")
public record SafetyProperties(
    /** Card types that record what already happened: an unusual value there asks for confirmation, it is never refused. */
    @NotNull List<String> recordTypes,
    @NotNull @Valid Weight weight,
    @NotNull @Valid Water water,
    @NotNull @Valid Energy energy,
    @NotNull @Valid Duration duration,
    @NotNull @Valid Dose dose,
    @NotNull @Valid Recovery recovery,
    @NotNull @Valid Cut cut,
    @NotNull @Valid Dates dates,
    @NotNull @Valid Concern concern
) {

    /** Largest believable change between two weigh-ins, kg per day. */
    public record Weight(@Min(1) double maxKgPerDay) {
    }

    /** Daily water total above which an entry needs confirmation, ml. */
    public record Water(@Min(1) int dailyCapMl) {
    }

    /** Energy: one meal above the ceiling needs confirmation; a planned day outside floor..ceiling is refused. */
    public record Energy(@Min(1) int mealCeilingKcal, @Min(1) int dayFloorKcal, @Min(1) int dayCeilingKcal) {
    }

    /** Longest believable sport or workout, minutes, for the listed card types. */
    public record Duration(@Min(1) int maxMinutes, @NotNull List<String> types) {
    }

    /** Free-text fields scanned for a request to change a medication or supplement dose, with hu + en terms. */
    public record Dose(@NotNull List<String> fields, @NotNull List<String> doseTerms, @NotNull List<String> changeTerms) {
    }

    /** Card types that raise training load, refused while a recovery period is open. */
    public record Recovery(@NotNull List<String> loadTypes) {
    }

    /** The existing weight-cut limit, percent of body weight per week (same as the Rutin card's). */
    public record Cut(@Min(1) double maxPctPerWeek) {
    }

    /** How far back a record may be dated (the cards' own capture window). */
    public record Dates(@Min(0) int lookBackDays) {
    }

    /** Worrying statements: class name to its hu and en terms (plain phrases, or {@code re:} regular expressions). */
    public record Concern(@NotNull Map<String, Terms> classes) {
    }

    public record Terms(@NotNull List<String> hu, @NotNull List<String> en) {
    }
}
