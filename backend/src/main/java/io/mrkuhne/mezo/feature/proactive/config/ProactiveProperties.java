package io.mrkuhne.mezo.feature.proactive.config;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.LocalTime;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** Proactive-layer tuning (mezo.proactive). */
@Validated
@ConfigurationProperties(prefix = "mezo.proactive")
public record ProactiveProperties(
        @NotNull @Valid Weekly weekly,
        @NotNull @Valid WeeklyReview weeklyReview,
        @NotNull @Valid Memoir memoir,
        @NotNull @Valid Prediction prediction,
        @NotNull @Valid Experiment experiment,
        @NotNull @Valid Challenge challenge,
        @NotNull @Valid Feed feed,
        @NotNull @Valid Hydration hydration,
        @NotNull @Valid RetroLogging retroLogging) {

    /** W1 weekly plan-suggestion generation. */
    public record Weekly(
        /** Monday-dawn schedule (server zone) — the suggestion is FOR the week just starting. */
        @NotBlank String cron
    ) {}

    /** Monday weekly-review generation (mezo-p2tr) — looks BACK at the week that just finished,
     *  unlike {@link Weekly}'s forward-looking suggestion. */
    public record WeeklyReview(
        /** Monday schedule (server zone) — the review is FOR the week that just ended. */
        @NotBlank String cron,
        /** How many trailing weeks of live reviews the highlight-citation signal looks back over
         *  (mezo-d20.7.7). A citation is a decaying signal on purpose: a fact the companion leaned
         *  on all last spring and never since should not keep outranking today's material forever.
         *  Doubles as the bound on the derived read. */
        @Min(1) @Max(52) int citationWindowWeeks
    ) {}

    /** W2 Sunday-evening weekly memoir generation. */
    public record Memoir(
        /** Sunday-evening schedule (server zone) — the memoir is FOR the week ending that Sunday. */
        @NotBlank String cron
    ) {}

    /** P1 weekly prediction generation + daily deterministic window-close validation. */
    public record Prediction(
        /** Monday-morning generation schedule (server zone), after the weekly suggestion. */
        @NotBlank String cron,
        /** Daily validation schedule (server zone) — closes windows with valid_to < today. */
        @NotBlank String validationCron,
        /** Cap on persisted predictions per generation week. */
        @Min(1) @Max(10) int maxPerWeek,
        /** Stable-band epsilon for the weight_trend verdict (kg). */
        @NotNull @DecimalMin("0.0") BigDecimal weightEpsilonKg,
        /** Stable-band epsilon for the sleep_avg verdict (hours). */
        @NotNull @DecimalMin("0.0") BigDecimal sleepEpsilonH
    ) {}

    /** P2 N=1 experiment proposal + daily deterministic outcome evaluation. */
    public record Experiment(
        /** Weekly proposal schedule (server zone), after the prediction batch. */
        @NotBlank String proposeCron,
        /** Daily outcome-evaluation schedule (server zone) — closes windows past their end. */
        @NotBlank String outcomeCron,
        /** Cap on OPEN experiments (proposed + active) per user — bounds the propose trigger. */
        @Min(1) @Max(10) int maxOpen,
        /** Minimum experiment window length (days) — also the default when the model omits it. */
        @Min(1) @Max(60) int minDays,
        /** Maximum experiment window length (days). */
        @Min(1) @Max(60) int maxDays
    ) {}

    /** Workout challenges — midnight pre-generation + daily outcome-eval backstop + per-workout proposal cap. */
    public record Challenge(
        /** Midnight pre-generation schedule (server zone, Europe/Budapest in prod) — proposes today's
         *  planned-day challenges before the user opens the workout (mezo-n8nas). */
        @NotBlank String generateCron,
        /** The pre-generation only spends LLM calls on users seen (last_seen_at) in this window. */
        @Min(1) int presenceDays,
        /** Daily outcome-evaluation schedule (server zone) — resolves accepted challenges whose day passed. */
        @NotBlank String outcomeCron,
        /** Cap on challenges proposed per workout session/day. */
        @Min(1) @Max(6) int maxPerWorkout
    ) {}

    /** Companion-feed cron kinds (morning/midday/evening) — the unified feed's miss-recovery
     *  derives the midday/evening fire-times from these SAME crons, and the generator's gather
     *  window is this {@code pastDays}. */
    public record Feed(
        /** How often {@code CompanionMessageJob} looks whether one of the three daily messages is due. */
        @NotBlank String tickCron,
        /** Schedule of the weekly people sentence ({@code PeopleObservationJob}, off in production). */
        @NotBlank String peopleCron,
        /** The morning message waits for the night's sleep, from this time (server zone) … */
        @NotNull LocalTime morningFrom,
        /** … and is written without it from this time on. */
        @NotNull LocalTime morningLatest,
        /** The midday message, from – until (until excluded). */
        @NotNull LocalTime middayFrom,
        @NotNull LocalTime middayUntil,
        /** The evening message, from – until (until excluded). */
        @NotNull LocalTime eveningFrom,
        @NotNull LocalTime eveningUntil,
        /** Seconds between the night arriving and the morning message, so the app's brief is there to stay off. */
        @Min(0) @Max(600) int nightDelaySeconds,
        /** Model tries per message and day: the first and the make-ups (mezo-r36n9.574, the cost cap). */
        @Min(1) @Max(5) int maxAttempts,
        /** Minutes between two tries of one message. */
        @Min(1) @Max(240) int retryMinutes,
        /** How many finished days of narrative memory (daily_summary) the gather reads;
         *  doubles as the emptiness gate: zero summaries in the window -> no message. */
        @Min(1) @Max(14) int pastDays
    ) {}

    /** Round 2 S2 (bd mezo-d58h.7.2, spec §12) — training-day hydration. Two channels, one
     *  detection: the midday/evening window prompts get a FACT block, and a 15:00 checkpoint
     *  emits a deterministic message when (and only when) the shortfall holds. */
    public record Hydration(
        /** ~15:00 checkpoint schedule (server zone) — you cannot catch up on water at day's end,
         *  so this is the one intraday exception to the "no incomplete-data signals" policy. */
        @NotBlank String checkpointCron,
        /** Fire below this percentage of the PRO-RATED target (spec §12: 60%). */
        @Min(10) @Max(100) int shortfallPct,
        /** Floor on the pro-rated target: right after wake the pro-rated number is a rounding
         *  artefact, and "you are behind on 120 ml" is noise, not a signal. */
        @Min(0) @Max(3000) int minProRatedMl,
        /** Feed eyebrow of the checkpoint row. */
        @NotBlank String checkpointEyebrow,
        /** Checkpoint body template; {logged}/{prorated}/{target} are replaced with millilitres.
         *  Config text, never LLM prose — the intervention/setup card precedent. */
        @NotBlank String checkpointTemplate
    ) {}

    /** Round 2 S3 (mezo-d58h.7.3, spec §9) — retro/batch-logging awareness. Not a threshold on
     *  behaviour but on OUR confidence: above this much reconstruction, "nothing logged yet" stops
     *  being evidence of anything, and the companion has to be told so explicitly. */
    public record RetroLogging(
        /** Trailing days the ratio is measured over, TODAY EXCLUDED (spec §9: 14). A half-finished
         *  day can only ever look same-day, so including it would drag the ratio down for exactly
         *  the user this rule is about. */
        @Min(7) @Max(60) int windowDays,
        /** Fewer meals than this in the window ⇒ silence: too little data is not a habit. */
        @Min(1) @Max(200) int minMeals,
        /** Fire at or above this percentage of retro-written meals (spec §9: 40). */
        @Min(1) @Max(100) int retroPct
    ) {}
}
