package io.mrkuhne.mezo.feature.goal.engine;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import java.math.BigDecimal;
import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * Binds {@code mezo.goal.*} — the grounded-research tunables for the G5 goal engine (TDEE
 * bootstrap + projection + eval gate + prescription). See
 * docs/references/configuration_conventions.md.
 *
 * <p>Every magic number the engine services (G5 Tasks 5–8) consume lives here so there are no
 * hardcoded constants or {@code @Value} usages downstream. Each field documents its research
 * range as a {@code //} comment; the default sits inside (or at the recommended end of) that band.
 */
@Validated
@ConfigurationProperties(prefix = "mezo.goal")
public record GoalEngineProperties(

    /** NEAT lifestyle multipliers (BMR → TDEE baseline), looked up by activity level in Task 5. */
    @NotNull @Valid Neat neat,

    /** Energy density of body mass (kcal per kg). Default 7700; research band 6000–7700. */
    @NotNull @Min(6000) @Max(7700) Integer kcalPerKg,

    /** Protein-target tunables (g per kg of body weight / lean body mass). */
    @NotNull @Valid Protein protein,

    /** Weight-change rate tunables (% of body weight per week). */
    @NotNull @Valid Rate rate,

    /** Training-volume guard tunables (weekly sets per muscle). */
    @NotNull @Valid Volume volume,

    /** Strength-guard tunables (estimated 1RM breach gate). */
    @NotNull @Valid Strength strength,

    /** EWMA smoothing tunables for the weight-trend engine. */
    @NotNull @Valid Ewma ewma,

    /** Diet-split tunables (slice 1): preset fat energy-shares + the fat g/kg floor. */
    @NotNull @Valid Diet diet,

    /**
     * Adaptive-thermogenesis haircut applied to the daily target (kcal/day). Default 0 (off);
     * optional research band 100–200 once metabolic adaptation is observed.
     */
    @NotNull @Min(0) @Max(200) Integer thermogenesisHaircutKcalPerDay,

    /** ± uncertainty band (kcal/day) around a bootstrapped TDEE before real intake data lands. */
    @NotNull @Positive Integer bootstrapUncertaintyKcal,

    /** Suggest+approve trigger tunables (slice 4). */
    @NotNull @Valid Suggestion suggestion,

    /** Weekly adaptive-review tunables (slice 5): correction clamp, dead-band, sleep-debt guard window. */
    @NotNull @Valid Adaptive adaptive,

    /** State-led overview tolerance around the signed target rate. */
    @NotNull @Valid Overview overview,

    /** Learned-expenditure tunables (mezo-zz91i, spec 2026-09-26-learned-expenditure-design §5). */
    @NotNull @Valid Expenditure expenditure
) {

    /**
     * NEAT (non-exercise activity thermogenesis) multipliers per lifestyle band. The lifestyle band
     * is the NON-exercise daily life; training energy is added explicitly (weekly scheduled EAT), never
     * baked into this multiplier. {@code mixed} is the engine default when the band is unknown.
     */
    public record Neat(
        @NotNull @Positive Double desk,      // 1.20 — desk job, few steps
        @NotNull @Positive Double mixed,     // 1.35 — on feet a fair bit — DEFAULT
        @NotNull @Positive Double physical   // 1.50 — physical job, on feet all day
    ) {
        /** Maps a {@code BiometricProfile.activityLevel} (DESK|MIXED|PHYSICAL, case-insensitive) to its
         *  NEAT multiplier; {@code mixed} (1.35) for null/unknown. */
        public Double forLevel(String activityLevel) {
            if (activityLevel == null) {
                return mixed;
            }
            return switch (activityLevel.trim().toUpperCase()) {
                case "DESK" -> desk;
                case "PHYSICAL" -> physical;
                default -> mixed; // MIXED + any legacy/unknown value
            };
        }

        /** Step anchors of the three bands (Rutin, mezo-r36n9.317): ≤ 4 000 → desk, 8 000 → mixed, ≥ 12 000 → physical. */
        public static final int STEPS_DESK = 4000;
        public static final int STEPS_MIXED = 8000;
        public static final int STEPS_PHYSICAL = 12000;

        /**
         * The NEAT multiplier refined by the daily step count: interpolated linearly between the band anchors and kept
         * within one band of the chosen level (a desk worker's steps never claim a physical job). No steps (null or
         * ≤ 0) → the level's own factor.
         */
        public Double forProfile(String activityLevel, Integer stepsPerDay) {
            double level = forLevel(activityLevel);
            if (stepsPerDay == null || stepsPerDay <= 0) {
                return level;
            }
            double bySteps;
            if (stepsPerDay <= STEPS_DESK) {
                bySteps = desk;
            } else if (stepsPerDay >= STEPS_PHYSICAL) {
                bySteps = physical;
            } else if (stepsPerDay <= STEPS_MIXED) {
                bySteps = desk + (mixed - desk) * (stepsPerDay - STEPS_DESK) / (double) (STEPS_MIXED - STEPS_DESK);
            } else {
                bySteps = mixed + (physical - mixed) * (stepsPerDay - STEPS_MIXED) / (double) (STEPS_PHYSICAL - STEPS_MIXED);
            }
            double low = level == physical ? mixed : desk;
            double high = level == desk ? mixed : physical;
            return Math.min(Math.max(bySteps, low), high);
        }
    }

    /** Protein-target tunables — body-weight (BW) and lean-body-mass (LBM) bases. */
    public record Protein(
        @NotNull @Positive Double gPerKgBwDefault, // 2.0 — BW-based default
        @NotNull @Positive Double gPerKgBwFloor,   // 1.6 — BW-based lower bound
        @NotNull @Positive Double gPerKgBwCeil,    // 2.2 — BW-based upper bound
        @NotNull @Positive Double gPerKgLbmLow,    // 2.3 — LBM-based lower bound
        @NotNull @Positive Double gPerKgLbmMid,    // 2.7 — LBM-based middle (moderate tier)
        @NotNull @Positive Double gPerKgLbmHigh,   // 3.1 — LBM-based upper bound
        @NotNull @Positive Double gPerKgBwCap      // 2.6 — absolute BW-based cap
    ) {
    }

    /** Weight-change rate tunables, expressed as % of body weight per week. */
    public record Rate(
        @NotNull @Positive Double targetPctPerWeek, // 0.7 — recommended target
        @NotNull @Positive Double capPctPerWeek,    // 1.0 — hard cap
        @NotNull @Positive Double bandLow,          // 0.5 — sustainable band lower bound
        @NotNull @Positive Double bandHigh          // 1.0 — sustainable band upper bound
    ) {
    }

    /** Training-volume guard tunables (weekly hard sets per muscle group). */
    public record Volume(
        @NotNull @Positive Integer maintenanceSets, // 8 — maintenance volume floor
        @NotNull @Positive Integer warnBelow        // 6 — warn when weekly sets drop below this
    ) {
    }

    /** Strength-guard tunables. */
    public record Strength(
        // -5.0 — flag a strength regression when estimated 1RM drops by this % or more.
        @NotNull Double e1rmBreachPct
    ) {
    }

    /** EWMA smoothing tunables for the weight-trend engine. */
    public record Ewma(
        // 7 — calendar-day half-life (owner 2026-12-10: Hacker's Diet 10 %/day ≈ 6.6 d)
        @NotNull @Min(5) @Max(14) Integer halfLifeDays,
        // 0.5 — one reading after a long gap moves the trend at most halfway
        @NotNull @Positive @DecimalMax("1.0") Double maxStepWeight
    ) {
    }

    /** Diet-split tunables. Fat share = fraction of segment kcal; floor per ISSN (~0.5 g/kg). */
    public record Diet(
        @NotNull @Positive Double fatShareBalanced, // 0.275 — reproduces the pre-slice-1 FE constant
        @NotNull @Positive Double fatShareLowFat,   // 0.20
        @NotNull @Positive Double fatShareLowCarb,  // 0.40
        @NotNull @Positive Double fatShareHighCarb, // 0.22
        @NotNull @Positive Double fatFloorGPerKg,   // 0.6 — hormonal-health fat minimum (mezo-r36n9.339)
        @NotNull @Positive Double fatShareHighProtein, // 0.25
        @NotNull @Positive Integer ketoCarbsCapG,    // 50 — keto's daily carbohydrate cap
        @NotNull @Positive Double highProteinBonusGPerKg, // 0.3 — high_protein on top of the tier
        @NotNull @Positive Double proteinFloorGPerKg // 1.6 — what protein never drops under when kcal is short
    ) {
        /** Fat energy-share for a preset; custom reads the request's tenths-of-percent; unknown → balanced. */
        public double fatShareFor(String preset, Integer fatPctX10) {
            if (preset == null) {
                return fatShareBalanced;
            }
            return switch (preset) {
                case "low_fat" -> fatShareLowFat;
                case "low_carb" -> fatShareLowCarb;
                case "high_carb" -> fatShareHighCarb;
                case "high_protein" -> fatShareHighProtein;
                case "custom" -> fatPctX10 == null ? fatShareBalanced : fatPctX10 / 1000.0;
                default -> fatShareBalanced;
            };
        }
    }

    /**
     * Meso goalPreset → suggested goal trajectory. The preset vocabulary is FE-OWNED strings
     * (frontend/src/data/train/train.ts GOAL_PRESETS ids; backend only stores/echoes them —
     * mezo-dq60), so the mapping is config, not an enum: an unknown/new preset simply has no
     * opinion. Absent key = no suggestion (strength/sport are trajectory-neutral).
     */
    public record Suggestion(
        @NotNull Map<String, String> presetTrajectory
    ) {
    }

    /**
     * Weekly adaptive-review tunables. The correction is
     * {@code clamp((targetRate − observedRate) × kcalPerKg ÷ 7, ±maxStepKcal)} — deliberately small
     * steps (RP's unsmoothed 200g→50g jumps are the anti-pattern; MacroFactor-style smoothing).
     */
    public record Adaptive(
        @NotNull @Min(50) @Max(300) Integer maxStepKcal,        // 120 — max suggested change per week
        @NotNull @Min(10) @Max(150) Integer deadBandKcal,       // 50 — below this, no suggestion at all
        @NotNull @Min(3) @Max(14) Integer sleepDebtNights,      // 7 — guard window (spec §6.6: 7-day)
        @NotNull @Min(2) @Max(14) Integer sleepDebtMinNights,   // 4 — honest small-n gate
        @NotNull @Positive Double sleepDebtDeficitHours          // 5.0 — cumulative deficit that trips the guard
    ) {
    }

    /** Course classification tolerances; both are intentionally server-owned. */
    public record Overview(
        @NotNull @DecimalMin("0") BigDecimal rateTolerancePercent,
        @NotNull @DecimalMin("0") BigDecimal rateToleranceFloorKgPerWeek
    ) {
    }

    /**
     * Learned expenditure (mezo-zz91i): the Kalman filter's noise model (§5.2), the usable-day
     * classifier (§5.3) and the weekly step policy (§5.4). The prior SD is
     * {@link GoalEngineProperties#bootstrapUncertaintyKcal()}.
     */
    public record Expenditure(
        @NotNull Boolean enabled,                                   // true — global switch (Part 2 adds a per-user one)
        @NotNull @Min(28) @Max(365) Integer windowDays,             // 120 — history replayed each run
        @NotNull @Positive Double sigmaScaleKg,                     // 0.35 — scale noise
        @NotNull @Positive Double sigmaTissueKg,                    // 0.02 — daily tissue process noise
        @NotNull @Positive Double sigmaInitMassKg,                  // 0.5 — m₀ prior SD at the first weigh-in
        @NotNull @Positive Double sigmaInitWaterKg,                 // 0.3 — w₀ prior SD at the first weigh-in
        @NotNull @DecimalMin("0") Double intakeErrorPct,            // 0.10 — logged-intake error
        @NotNull @Positive Integer sigmaUnknownKcal,                // 800 — an unknown-intake day
        @NotNull @DecimalMin("0") @jakarta.validation.constraints.DecimalMax("0.99") Double waterPhi, // 0.90
        @NotNull @Positive Double sigmaWaterKg,                     // 0.20
        @NotNull @Positive Double sigmaBaseKcal,                    // 12 — base drift per day
        @NotNull @DecimalMin("0") Double glycogenKgPerG,            // 0.007 — +200 g/day carbs → +1.4 kg
        @NotNull @Positive Double glycogenMaxKg,                    // 2.0
        @NotNull @Positive Double glycogenAlpha,                    // 0.4 — carb EWMA per usable day
        @NotNull @Positive Double suspiciousRatio,                  // 0.60 — of the user's 28-day median
        @NotNull @Min(7) @Max(60) Integer referenceDays,            // 28
        @NotNull @Min(1) @Max(28) Integer minReferenceDays,         // 5
        @NotNull @Min(1) @Max(28) Integer minUsableDays,            // 10 — eligibility: usable days in the last 28
        @NotNull @Min(1) @Max(7) Integer minUsableDaysPerWeek,      // 4 — below: HOLDING
        @NotNull @Min(1) @Max(7) Integer minWeighInDaysPerWeek,     // 2 — below: HOLDING
        @NotNull @Min(10) @Max(400) Integer maxStepKcal,            // 150
        @NotNull @Min(0) @Max(200) Integer deadBandKcal,            // 30
        @NotNull @Positive Double maxDeviation,                     // 0.35 — rails around the formula base
        @NotNull @Positive Double minBaseBmrRatio,                  // 1.10 — rail: base ≥ BMR × this
        @NotNull @Positive Integer highConfidenceSdKcal,            // 100
        @NotNull @Positive Integer mediumConfidenceSdKcal,          // 200
        @NotNull @Positive Double waterEventKg                      // 0.8 — glycogen jump over 7 days the explainer calls "víz"
    ) {
    }
}
