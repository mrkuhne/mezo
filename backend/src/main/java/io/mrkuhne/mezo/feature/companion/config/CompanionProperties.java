package io.mrkuhne.mezo.feature.companion.config;

import org.hibernate.validator.constraints.time.DurationMin;
import java.time.Duration;
import jakarta.validation.Valid;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;

import java.util.List;
import java.util.Map;

/** Companion tuning (mezo.companion). LLM model tiers per ADR 0008 — config, never code. */
@Validated
@ConfigurationProperties(prefix = "mezo.companion")
public record CompanionProperties(
    @NotNull @Valid Llm llm,
    @NotNull @Valid Chat chat,
    @NotNull @Valid Snapshot snapshot,
    @NotNull @Valid Tools tools,
    @NotNull @Valid Facts facts,
    @NotNull @Valid Extraction extraction,
    @NotNull @Valid Advisors advisors,
    @NotNull @Valid Embedding embedding,
    @NotNull @Valid Summary summary,
    @NotNull @Valid Consolidation consolidation,
    @NotNull @Valid Recall recall,
    @NotNull @Valid Patterns patterns,
    @NotNull @Valid Hypotheses hypotheses,
    @NotNull @Valid HabitSuggest habitSuggest,
    @NotNull @Valid LifegoalPropose lifegoalPropose,
    @NotNull @Valid Transcription transcription,
    @NotNull @Valid AmbientRecall ambientRecall,
    @NotNull @Valid Graph graph,
    @NotNull List<@Valid Intervention> interventions,
    @NotNull @Valid Turn turn
) {
    /**
     * Provider selection and model tiers (ADR 0008 + mezo-ozri spec §M1/§A1; swap = YAML edit, no
     * code change).
     *
     * <p>Tiers are held PER PROVIDER rather than as one flat pair, because both providers are live
     * at once (spec §P1): {@code provider} only decides which adapter answers a chat turn, while the
     * Gemini tiers stay load-bearing for audio, vision and the fallback no matter what it says.
     */
    public record Llm(
        /** Which adapter is the primary CompanionLlm. GEMINI = the shipped default (ADR 0008). */
        @NotNull LlmProvider provider,
        /** google-genai tiers — also what serves every per-call-kind GEMINI exception. */
        @NotNull @Valid Tier gemini,
        /** openai tiers — inert while provider is GEMINI, but always bound so a switch is a YAML edit. */
        @NotNull @Valid Tier openai,
        /** Claude tiers, independently routable from the other providers. */
        @NotNull @Valid Tier claude,
        /**
         * Per-CallKind exceptions to {@code provider} (spec §A1). Only TRANSCRIBE and VISION are
         * honoured today, and only by {@code OpenAiCompanionLlm}, which delegates those two
         * overloads to the Gemini adapter: no GPT-5.6 model has an audio endpoint at all, and
         * {@code TranscriptionService} sends its inline audio through the CHAT port, so
         * feature-level routing could never catch it. An absent or unknown key simply means "the
         * active provider" — never a boot failure.
         */
        @NotNull Map<CallKind, LlmProvider> perCallKind
    ) {
        /** The chat style rules of the provider that answers chat turns; "" when it has none. */
        public String chatStyle() {
            return block(active().chatStyle());
        }

        /** The look-up planner rules of the provider that answers chat turns; "" when it has none. */
        public String plannerStyle() {
            return block(active().plannerStyle());
        }

        private Tier active() {
            return switch (provider) {
                case GEMINI -> gemini;
                case OPENAI -> openai;
                case CLAUDE -> claude;
            };
        }

        private static String block(String rules) {
            return rules == null || rules.isBlank() ? "" : "\n" + rules.strip() + "\n";
        }

        /**
         * One provider's model routing (mezo-ozri.4): the two tier defaults plus the overrides that
         * make a single feature's or a single call-kind's model a YAML edit. Held PER PROVIDER on
         * purpose — a model id only means something to the vendor that can serve it, and the Gemini
         * block stays load-bearing under {@code provider: openai} (audio, vision, fallback), so one
         * flat table could hand the Gemini client a GPT id on a delegated call.
         */
        public record Tier(
            @NotBlank String chatModel,   // cheap/fast — every conversational turn
            @NotBlank String smartModel,  // smart tier — the 19 completeSmart call sites
            /**
             * Where a BUDGET-DEGRADED call lands (mezo-ozri.6, spec §C1's 70% step). Blank or absent
             * ⇒ this provider's own {@code chatModel}, which is already the cheap tier. Per PROVIDER
             * and never one flat key: a model id only means something to the vendor that serves it,
             * and the Gemini block still answers the audio and vision calls the OpenAI adapter
             * delegates here.
             */
            String degradeModel,
            /**
             * {@code LlmCallContext.feature()} -> model id. Bracket-quote the key in YAML
             * ({@code "[companion_chat]"}): the binder splits map keys on dots and relaxed-binds the
             * rest. An unmatched or blank value means the tier default — config never fails a call.
             */
            Map<String, String> featureModels,
            /**
             * {@code CallKind} -> model id. Wins over {@code featureModels}: a kind states a
             * capability the model must have, a feature only states a preference.
             */
            Map<CallKind, String> callKindModels,
            /** Per-tier reasoning effort. OpenAI-only today; the Gemini adapter ignores it. */
            @Valid ReasoningEffort reasoningEffort,
            /**
             * {@code LlmCallContext.feature()} -> how long ONE attempt may take (mezo-r36n9.231).
             * Unmatched = the client library's default: 60 s, after which the attempt is abandoned
             * and restarted from scratch, up to 3 times. OpenAI only. The retry COUNT is not
             * settable per call (Spring AI 2.0.1 ignores it there).
             */
            Map<String, @NotNull @DurationMin(seconds = 1) Duration> requestTimeouts,
            /**
             * Extra style rules for the chat voice when THIS provider answers (mezo-r36n9.503); blank = none, the
             * voice is then byte for byte the shared one. The same voice reads differently to different model
             * families: Claude follows "you may have an opinion" in full and writes three times as much.
             */
            String chatStyle,
            /**
             * Extra rules for the chat's look-up planner when THIS provider plans (mezo-r36n9.503); blank = none.
             * The cheap Claude model plans at a twentieth of the price but asks for a day too few without them.
             */
            String plannerStyle,
            /**
             * {@code LlmCallContext.feature()}, or {@code feature/operation} -> extra instructions for that ONE AI
             * function when THIS provider answers (mezo-r36n9.534); the operation key wins. Bracket-quote the key in
             * YAML. The adapter appends the block, never prepends it; unmatched or blank = the prompt is byte for byte
             * the shared one. Per provider, because an instruction that lifts one model family's accuracy is not
             * measured for another.
             */
            Map<String, String> featureStyles
        ) {
            /** Without any provider-specific rules. */
            public Tier(String chatModel, String smartModel, String degradeModel, Map<String, String> featureModels,
                        Map<CallKind, String> callKindModels, ReasoningEffort reasoningEffort,
                        Map<String, Duration> requestTimeouts) {
                this(chatModel, smartModel, degradeModel, featureModels, callKindModels, reasoningEffort,
                    requestTimeouts, null, null, null);
            }

            /**
             * The three routing knobs are OPTIONAL by construction: the binder hands a record
             * component {@code null} both for an omitted key and for an explicitly empty one
             * ({@code feature-models: {}}), so a @NotNull on them would turn "I configured no
             * overrides" — the shipped state — into a boot failure.
             *
             * <p>{@code @ConstructorBinding} names this one for the binder: with the shorter constructor above
             * next to it, Boot would otherwise bind nothing and report the whole tier as null.
             */
            @org.springframework.boot.context.properties.bind.ConstructorBinding
            public Tier {
                featureModels = featureModels == null ? Map.of() : featureModels;
                callKindModels = callKindModels == null ? Map.of() : callKindModels;
                requestTimeouts = requestTimeouts == null ? Map.of() : requestTimeouts;
                featureStyles = featureStyles == null ? Map.of() : featureStyles;
                reasoningEffort = reasoningEffort == null ? new ReasoningEffort(null, null, null) : reasoningEffort;
            }

            /**
             * The cheapest quality lever there is (spec §Q1) — same token price, more thinking.
             * {@code null} on a tier means "send nothing", i.e. the provider's own default stands;
             * that is the shipped state until mezo-641c measures what each tier should carry. NOT
             * honoured on a tool-carrying request: {@code /v1/chat/completions} rejects tools +
             * effort outright (mezo-ozri.3), so that path pins {@code none} regardless.
             */
            public record ReasoningEffort(
                // The trailing "?" is load-bearing: an empty yml key (`chat:`) binds to "", not null,
                // and the shipped config states both keys empty on purpose. The router reads blank
                // as unset; the enumeration is here so a TYPO fails at boot instead of at the API.
                // The five values are the ones GPT-5.6 actually accepts, probed live against both
                // tiers (mezo-641c S0): `minimal` and `max` were in the first draft on second-hand
                // information and are rejected with HTTP 400 ("does not support ... Supported
                // values are: 'none', 'low', 'medium', 'high', and 'xhigh'"), so allowing them here
                // only moved a boot-time typo failure to a run-time outage.
                @Pattern(regexp = "(none|low|medium|high|xhigh)?") String chat,
                @Pattern(regexp = "(none|low|medium|high|xhigh)?") String smart,
                /**
                 * {@code LlmCallContext.feature()} -> effort; wins over the tier value
                 * (mezo-r36n9.225). A {@code feature/operation} key wins over the bare feature
                 * (mezo-r36n9.486). Bracket-quote the key in YAML. Unmatched or blank = the tier's.
                 */
                Map<String, @Pattern(regexp = "(none|low|medium|high|xhigh)?") String> features
            ) {
                public ReasoningEffort {
                    features = features == null ? Map.of() : features;
                }
            }
        }
    }

    /** Chat turn tuning — history window fed into the prompt + auto-title truncation. */
    public record Chat(
        /** How many prior messages (user+assistant rows, 20 ≈ 10 turns) are windowed into the system prompt. */
        @Min(0) @Max(200) int historyWindow,
        /** Auto-title = first user message truncated to this many chars (DB column caps at 120). */
        @Min(10) @Max(120) int titleMaxChars
    ) {}

    /** Context-snapshot (V0.3) windows — how much of "today" the system prompt carries. */
    public record Snapshot(
        /** How many days back the train digest (gym/sport/run counts) looks, including today. */
        @Min(1) @Max(30) int digestDays,
        /** The latest check-in note is included verbatim, truncated to this many characters. */
        @Min(0) @Max(1000) int checkinNoteMaxChars,
        /**
         * The workout-level closing note (mezo-d20.13) is included VERBATIM, truncated to this
         * many characters — never summarized. The note is the user's own sentence about how the
         * session went, and summarizing it is what destroys the numbers, hedges and specifics
         * that make it worth carrying at all; truncation is honestly lossy, rewriting fabricates.
         * 0 turns the injection off. Applies per note, and the snapshot rides EVERY chat turn.
         */
        @Min(0) @Max(1000) int workoutNoteMaxChars,
        /**
         * mezo-x6oa: how many ACTIVE people (newest mention first) the [Emberek] block of the chat
         * snapshot lists — name, relationship, this week's mention count and mood direction, one
         * line each, never quotes. 0 turns the block off entirely (it is omitted, not "nincs adat").
         */
        @Min(0) @Max(30) int peopleMaxPersons,
        /**
         * mezo-iizd.10: hány aktív életcél-sort mutat a [Célok] blokk (chat ÉS reggeli variáns).
         * 0 = a blokk teljesen elmarad (omit, nem "nincs adat").
         */
        @Min(0) @Max(10) int lifegoalMaxGoals
    ) {}

    /** V1.1→facts-always (mezo-d6ivw.8): EVERY enabled fact rides in every prompt; the cap is a
     *  safety brake only (owner set 200, 2026-09-27) — trimming is logged, never silent. */
    public record Facts(
        /** Safety ceiling on the injected block — strongest facts survive a trim (never a working limit). */
        @Min(1) @Max(500) int promptCap,
        /** V3.3: freshly promoted pattern-facts younger than this many days get an in-chat acknowledgment block (0 = off). */
        @Min(0) @Max(30) int patternAckDays
    ) {}

    /** V1.2 post-turn fact extraction — async, per-turn, LLM-backed candidate capture. */
    public record Extraction(
        /** Master toggle — off removes the AFTER_COMMIT listener bean entirely (COMPANION_EXTRACTION_SWITCH). */
        boolean enabled,
        /** Max learned_fact candidates persisted per chat turn (dedupe runs before the cap). */
        @Min(1) @Max(10) int maxCandidatesPerTurn
    ) {}

    /** V1.3 post-response advisor chain — since S9.8, two deterministic checks: the clinical
     *  output check and the action-claim fabrication backstop; the LLM verdict is off the live
     *  path (see {@link io.mrkuhne.mezo.feature.companion.advisor.TurnVerdictCheck}). */
    public record Advisors(
        /** Master toggle — off removes the chain beans entirely (COMPANION_ADVISORS_SWITCH). */
        boolean enabled,
        /** Corrective re-prompts a violating answer gets before shipping degraded (old docs §4.5: 1). */
        @Min(0) @Max(2) int maxRetries,
        /** Prescription-med terms the clinical check guards (accent-folded contains-match). */
        @NotEmpty List<String> rxTerms,
        /** mezo-q0p5a: first-person PAST-tense action-claim terms the fabrication backstop
         *  guards (accent-folded, whole-word match with negator exclusion, not a plain
         *  contains-match) — the companion has no write tools, so a claim it performed one is
         *  always fabricated. */
        @NotEmpty List<String> actionClaimTerms,
        /**
         * mezo-indo: per-tool-output character cap in the verdict judge's payload. S9.8
         * (mezo-rj214.7, mezo-rj214.5) took {@link io.mrkuhne.mezo.feature.companion.advisor.TurnVerdictCheck}
         * off the live answer path — the
         * judge runs only offline now (its own IT against the scripted fake), so this bound serves
         * that instrument, not a live turn. Kept because the class still reads it.
         */
        @Min(0) @Max(4000) int toolResultMaxChars,
        /** mezo-indo: budget across ALL tool outputs in one verdict payload; past it a call keeps
         *  its line and its output is replaced with the honest "omitted" marker. Same S9.8 note as
         *  {@link #toolResultMaxChars} — offline-instrument-only since the judge left the live path. */
        @Min(0) @Max(20000) int toolResultsTotalMaxChars
    ) {}

    /** V2.1 embedding port — which provider model produces memory vectors (+ V2.2 pipeline tuning). */
    public record Embedding(
        /** mezo-lb2yb: which adapter answers {@code EmbeddingPort} — {@code gemini} (default; dev, CI,
         *  tests) or {@code openai} (production since the Gemini prepay credits ran dry, 2026-10-21).
         *  {@link #model} must name a model of THIS provider. */
        @NotBlank @Pattern(regexp = "gemini|openai") String provider,
        /** gemini-embedding-001 (bd mezo-c30) — the 768 dimension is structural (vector(768) schema + EmbeddingPort.DIMENSIONS), not config. */
        @NotBlank String model,
        /** V2.2: embed each completed chat turn (user+assistant as one unit, post-commit async) — off removes the listener bean (COMPANION_EMBED_TURNS_SWITCH). */
        boolean embedChatTurns,
        /** Upper cap on embedded content length (chars) per narrative unit (turn / summary). */
        @Min(200) @Max(20000) int embedMaxChars,
        /** W1.5: embed activity_log.text / check_in.note in the nightly sweep — off = the catch-up does nothing (the pass HEALS the toggle, never bypasses it). */
        boolean embedNotes,
        /** W1.5 length gate: below this many chars a note carries no retrieval value („fáradt vagyok") and is never embedded. */
        @Min(1) @Max(500) int noteMinChars,
        /** W1.5 blast-radius guard: at most this many note embeddings per user per nightly run — the first-run history backfill spreads over nights instead of one giant burst. */
        @Min(1) @Max(5000) int noteBatchSize
    ) {}

    /** V2.3 episodic recall (find_similar_past_days) — rank = similarity × exp(-age/τ). */
    public record Recall(
        /** τ: the recency half-scale in days — how fast an old day's relevance fades. */
        @Min(1) @Max(365) int decayDays,
        /** Upper clamp for the tool's k arg (how many days may be recalled per call). */
        @Min(1) @Max(10) int maxK,
        /** Raw-cosine-similarity floor — below it a match is noise, not a memory (0..1). */
        @DecimalMin("0.0") @DecimalMax("1.0") double minSimilarity,
        /** ANN candidates fetched before decay re-ranking (recall quality vs query cost). */
        @Min(1) @Max(100) int candidatePool,
        /** Per-memory render cap in the tool result (chars) — gist over full re-quote (token budget). */
        @Min(50) @Max(2000) int renderMaxChars
    ) {}

    /**
     * W3.1 always-on ambient recall (mezo-b3pp.12, spec §7.1) — the {@code [Emlékek]} block every
     * chat turn opens with. The ANN candidate pool and the per-item render cap are REUSED from
     * {@link Recall}; since W3.3 (mezo-b3pp.14, spec §7.3) the raw-cosine floor and the recency τ
     * are PER KIND-GROUP ({@link Group}) so the block is tuned from yml alone — no number lives in code.
     */
    public record AmbientRecall(
        /** Runtime kill-switch — off ⇒ no embed call and no block; the turn is otherwise unchanged. */
        boolean enabled,
        /** W3.2 coverage cutoff: a daily_summary hit older than this many days is not asked for at
         *  all — its covering weekly/monthly rung speaks for that stretch instead. The fine-grained
         *  rows and vectors stay in the store untouched (spec §12); only recall's reach changes. */
        @Min(1) @Max(3650) int weeklyShadowDays,
        /** Hard cap on the rendered block in ESTIMATED tokens (part of the ~6k memory budget). */
        @Min(100) @Max(6000) int maxTokens,
        /** W3.3 input (mezo-b3pp.27): skip the CURRENT conversation's own chat turns — they are
         *  already in the history window, recalling them is a duplicate. */
        boolean excludeCurrentConversation,
        /** daily_summary (inside the coverage window). */
        @NotNull @Valid Group dailySummary,
        /** weekly_summary + monthly_summary — the ladder rungs (W3.2), queried without a date floor. */
        @NotNull @Valid Group periodSummary,
        /** journal_entry + reflection + gratitude + decision. */
        @NotNull @Valid Group journal,
        /** chat_turn. */
        @NotNull @Valid Group chatTurn,
        /** activity_note + checkin_note. */
        @NotNull @Valid Group other
    ) {
        /** One kind-group's tuning: how many items may enter the block, the raw-cosine floor, and τ. */
        public record Group(
            /** Items allowed into the block (0 = the group is not even queried). */
            @Min(0) @Max(10) int cap,
            /** Raw-cosine floor — below it a match is noise, not a memory (0..1). */
            @DecimalMin("0.0") @DecimalMax("1.0") double minSimilarity,
            /** τ: the recency scale in days — rank = similarity × exp(-age/τ). */
            @Min(1) @Max(3650) int decayDays
        ) {}
    }

    /** W2.1 knowledge-graph tuning (spec §6.1) — traversal bounds + nightly maintenance knobs. */
    public record Graph(
        /** Neighborhood traversal depth from a seed node (W2.4). */
        @Min(1) @Max(3) int maxHops,
        /** Top-K neighbors returned by weight (W2.4). */
        @Min(1) @Max(20) int topK,
        /** Nightly edge-weight multiplicative decay (W2.5) — e.g. 0.99 = 1%/day fade. */
        @DecimalMin("0.9") @DecimalMax("1.0") double decayFactor,
        /** Edges below this weight are soft-deleted on the nightly pass (W2.5). */
        @DecimalMin("0.0") @DecimalMax("1.0") double pruneFloor,
        /** Hard cap on the rendered [Összefüggések] block (estimated tokens, W2.4). */
        @Min(1) int renderMaxTokens,
        /** Cap on GraphNode refs emitted per turn (mezo-b3pp.33) — topK edges yield up to 2×topK
         *  node refs (each edge has two endpoints) against the shared
         *  {@code tools.max-refs-per-turn} budget, and graph refs are added LAST, so an uncapped
         *  graph turn would fill the whole footer with graph chips and truncate tool/Memory refs
         *  mid-list. */
        @Min(1) @Max(20) int maxRefs,
        /** W2.2 edge structurer: suggestions below this confidence are dropped (edges start humble). */
        @DecimalMin("0.0") @DecimalMax("1.0") double edgeConfidenceFloor,
        /** W2.5 (mezo-b3pp.10): cron for the nightly GraphMaintenanceJob (server zone). */
        @NotBlank String cron,
        /** W2.5: candidate nodes (never confirmed/rejected) older than this many days are
         *  soft-deleted — the stale L2 inbox item gets swept off the list. */
        @Min(1) @Max(365) int candidateMaxAgeDays,
        /** W2.5: fresh pattern evidence (a same-night pattern_event snapshot for a promoted
         *  pattern) bumps that node's edges by this much, capped at 1.0 — decay's counterweight
         *  for evidence still arriving. */
        @DecimalMin("0.0") @DecimalMax("1.0") double reinforcementBump,
        /** mezo-b3pp.34: cap on {@code GraphTraversalService#seedsFor}'s ranked seed list — a
         *  chatty turn can folded-word-start-match many nodes, and once the seed set is most of
         *  the graph the neighborhood walk degenerates into "the globally strongest edges"
         *  regardless of what was asked. Ranked (title hit, then distinct token hits — ties left to
         *  the stable sort's own {@code created_at desc, id} row order, a TOTAL order so recency
         *  decides but the same turn still always produces the same seed set) before this cap
         *  truncates. */
        @Min(1) @Max(50) int maxSeeds
    ) {}

    /**
     * One W5.2 intervention library entry (bd mezo-b3pp.19, spec §9.2) — the library is CONFIG,
     * not DB. {@code channel}: {@code feed} = card only; {@code push} and {@code both} are
     * synonyms (user decision 2026-08-24) — every entry writes the feed card (it is the push
     * anchor and the „Segített?" home), the channel only decides whether a push also fires.
     * {@code key} feeds the {@code feedback_rollup} scope {@code intervention:<key>} (varchar(40)
     * minus the 13-char prefix ⇒ max 27).
     */
    public record Intervention(
        @NotBlank @Pattern(regexp = "[a-z0-9_]{1,27}") String key,
        @NotBlank @Pattern(regexp = "sustained_stress|sleep_debt|momentum_at_risk|recovery_needed|all_healthy|logging_gap|missed_workouts"
            + "|acute_bad_day|load_fuel_mismatch|rapid_weight_loss|joint_overuse|ignored_nudge|late_eating|protocol_lapse"
            + "|meal_rhythm_drift|energy_dip_meal_timing"
            + "|persistent_pain|poor_restedness|craving_streak|motivation_slump") String flag,
        @NotBlank @Pattern(regexp = "feed|push|both") String channel,
        @NotBlank @Size(max = 500) String textHu,
        @Min(1) @Max(8760) int cooldownHours,
        boolean quietHoursExempt
    ) {
    }

    /** V3.2 hypothesis loop — propose → critique → revise on the smart tier. Since Reflexió S2
     *  (mezo-eq85.2) the nightly {@code ReflectionJob} drives it: the schedule and the per-run cap
     *  moved to {@code mezo.companion.reflection} (cron + propose.max-per-night); only the two
     *  critique thresholds — which define what SURVIVES, not when it runs — stay here. */
    public record Hypotheses(
        /** Weighted-critique score at/above which a hypothesis persists (arch §4.7: 0.75). */
        @DecimalMin("0.0") @DecimalMax("1.0") double keepThreshold,
        /** Score at/above which a borderline hypothesis gets ONE revise+re-critique pass (§4.7: 0.50). */
        @DecimalMin("0.0") @DecimalMax("1.0") double reviseThreshold,
        /**
         * mezo-5543y — the COLD-START floor: the keep bar that applies while the account has no
         * open reflection-owned row at all. The critique prompt tells the model to score
         * {@code statistical} low when it cannot cite a concrete r/n, and that factor carries the
         * heaviest weight (0.35), so a FIRST hypothesis structurally cannot clear 0.75 — the loop
         * yielded nothing every night and no row ever existed to raise the next night's score.
         * Applied only after the revise pass has had its chance, so it lowers the bar without
         * costing quality.
         */
        @DecimalMin("0.0") @DecimalMax("1.0") double coldStartKeepThreshold
    ) {
        /** Cross-field: a floor ABOVE the normal bar would raise it on cold accounts — the exact
         *  inverse of what it is for — and one below the revise band would keep hypotheses the
         *  pipeline never even tries to improve. Jakarta cannot say either per field. */
        @AssertTrue(message = "revise-threshold <= cold-start-keep-threshold <= keep-threshold required")
        public boolean isColdStartFloorBetweenTheBands() {
            return coldStartKeepThreshold >= reviseThreshold && coldStartKeepThreshold <= keepThreshold;
        }
    }

    /** AI habit suggester (mezo-n5e9.3, ADR 0019) — smart-model propose-only chain-fill suggestions. */
    public record HabitSuggest(
        /** Max suggestions the adapter asks the model for / returns (HabitAiService's own
         *  sanitize step is a defensive bounds check, not a count clamp). */
        @Min(1) @Max(20) int maxSuggestions
    ) {}

    /** AI life-goal proposer (mezo-iizd) — cap on pillars the adapter asks the model for / returns. */
    public record LifegoalPropose(@Min(1) @Max(10) int maxPillars) {}

    /** Chat voice input (mezo-at8x.4) — the caps on an uploaded voice note. */
    public record Transcription(
        /** Service-level upload cap in bytes (container multipart caps sit above this). */
        @Min(1) int maxAudioBytes,
        /** Accepted audio mime types, base type only (MediaRecorder's `;codecs=` is stripped). */
        @NotEmpty List<String> allowedMimeTypes
    ) {}

    /** V3.1 nightly statistical pattern engine — Pearson over the metric-pair catalog. */
    public record Patterns(
        /** Cron for the nightly correlation job (server zone) — after the summary job by convention. */
        @NotBlank String cron,
        /** How many finished days back the correlation window reaches. */
        @Min(14) @Max(365) int lookbackDays,
        /** Minimum aligned sample size before a pair may surface at all (honest small-n gate). */
        @Min(3) @Max(60) int minN,
        /** Minimum observations on each side of a binary A metric before it may surface. */
        @Min(3) @Max(30) int minGroupN,
        /** V3.3: a confirmed pattern's promoted fact reinforces at most once per this many days —
         *  the nightly window slides by one day, so nightly increments would be the SAME evidence
         *  re-counted (and would crowd the top-N injection). */
        @Min(1) @Max(60) int reinforceCooldownDays,
        /** V3.4 ACWR/monotónia napi terhelése: ennyi kg gym-volumen ér egy sport-percet (közös skála). */
        @Min(1) @Max(10000) int loadGymKgPerMin,
        /** The metric-pair catalog — trim/re-lag pairs here; new metrics need a MetricKey entry. */
        @NotEmpty List<@Valid PatternPair> pairs
    ) {}

    /** One correlation candidate: two per-day metrics, an optional day lag, and its FE identity. */
    public record PatternPair(
        /** Stable pattern identity (uq (created_by, kind, pair_key)) — never rename a live key. */
        @NotBlank @jakarta.validation.constraints.Pattern(regexp = "[a-z0-9~-]{3,64}") String key,
        /** The FE PatternCategory chip. */
        @NotBlank @jakarta.validation.constraints.Pattern(regexp = "physiology|trigger|response") String category,
        /** Hungarian category chip label. */
        @NotBlank String label,
        /** The pattern card title (HU). */
        @NotBlank String title,
        /** Miért figyeljük — a Motor kártya „Amit keresünk" egysorosa (mezo-18bx). */
        @NotBlank String mechanism,
        /** Kérdés-cím a Motor kártyán — „Jobban alszol, ha…?" (mezo-fj1g). */
        @NotBlank String question,
        /** A mechanizmus által várt korreláció-irány (mezo-fj1g). */
        @NotBlank @jakarta.validation.constraints.Pattern(regexp = "positive|negative") String expectedDirection,
        /** Mit jelent EMBERÜL a pozitív r ennél a párnál — {erősség} behelyettesítővel (mezo-fj1g). */
        @NotBlank String whenPositiveHu,
        /** Ugyanez negatív r-re (mezo-fj1g). */
        @NotBlank String whenNegativeHu,
        @NotNull io.mrkuhne.mezo.feature.companion.service.MetricKey metricA,
        @NotNull io.mrkuhne.mezo.feature.companion.service.MetricKey metricB,
        /** metricB is read lagDays AFTER metricA's day (0 = same day). */
        @Min(0) @Max(7) int lagDays
    ) {}

    /** V2.2 nightly daily-summary job — the narrative memory's generator. */
    public record Summary(
        /** Cron for the nightly job (server zone), late enough that "yesterday" is truly finished. */
        @NotBlank String cron,
        /** How many finished days back the job checks and self-heals (idempotent catch-up = backfill). */
        @Min(1) @Max(60) int catchUpDays,
        /** V3.4 digest-gazdagítás: minőségi mezőnkénti karakter-cap (check-in/alvás/futás jegyzet,
         *  említés-kivonat, intention-reflexió). */
        @Min(0) @Max(1000) int noteMaxChars
    ) {}

    /**
     * W3.2 consolidation ladder (mezo-b3pp.13, spec §7.2) — the weekly/monthly rung generator's
     * schedules and how far back each run re-offers periods. The backfill windows double as the
     * self-heal: a period whose rung is missing (job off, LLM down, brand-new history) is picked
     * up by the next run instead of needing a one-off backfill command.
     */
    public record Consolidation(
        /** Weekly rung cron (server zone) — Monday dawn, after the nightly daily-summary job. */
        @NotBlank String weeklyCron,
        /** Monthly rung cron (server zone) — the 1st, after the weekly rung of the same dawn. */
        @NotBlank String monthlyCron,
        /** Finished weeks back each weekly run checks and fills (idempotent catch-up = backfill). */
        @Min(1) @Max(520) int backfillWeeks,
        /** Finished months back each monthly run checks and fills. */
        @Min(1) @Max(120) int backfillMonths
    ) {}

    /** V0.5 tool-calling tuning — per-turn budget + result-window clamps (token budget by construction). */
    public record Tools(
        /** Max recorded tool calls per chat turn; past it tools soft-fail with an honest in-band message. */
        @Min(1) @Max(20) int maxCallsPerTurn,
        /** Upper clamp for the day-window tool args (days=...). */
        @Min(1) @Max(60) int maxWindowDays,
        /** Upper clamp for get_weight_trend(weeks=...). */
        @Min(1) @Max(52) int maxTrendWeeks,
        /** Max refs persisted per turn (deduped, insertion-ordered). */
        @Min(1) @Max(30) int maxRefsPerTurn
    ) {}

    /**
     * How one chat turn is shaped (spec 2026-09-16). Gear + CHAT-branch effort landed with
     * S9.1–S9.3; planner and executor land dark with S9.4 and become operative in S9.5.
     * Per-gear reasoning-effort keys are DEFERRED to S9.5 (no per-call effort override exists on
     * the LLM seam yet; see the S9.4 plan's scope decisions).
     */
    public record Turn(
        boolean pipelineEnabled,
        @NotNull @Valid Gear gear,
        @NotNull @Valid Planner planner,
        @NotNull @Valid Executor executor,
        @NotNull @Valid Answerer answerer,
        @NotNull @Valid Replan replan,
        @NotNull @Valid Provenance provenance
    ) {
        /** Whether an UNSURE turn may spend one cheap call on a classifier, or falls straight to ANALYSIS. */
        public record Gear(boolean classifierEnabled) {}

        /** How many repair laps an unparseable/fully-rejected plan earns before the caller falls back (spec §6.3). */
        public record Planner(@Min(0) @Max(3) int repairAttempts) {}

        /** Parallel fan-out width and the per-step wait before a read is declared timed out (spec §6.4). */
        public record Executor(@Min(1) @Max(16) int parallelism,
                               @Min(100) @Max(60_000) long stepTimeoutMs,
                               /** mezo-r36n9.407: the wait of a step batch that drafts an action card. */
                               @Min(100) @Max(60_000) long proposeTimeoutMs) {}

        /**
         * The answerer's outcome-digest budgets (spec §6.5) — NOT the advisor's 700/3000: here the
         * digest is the answer's whole basis. chatEffort stays scaffolding (per-gear effort keys
         * deferred until the seam carries a per-call override; third deferral, deliberate).
         */
        public record Answerer(@NotBlank String chatEffort,
                               @Min(500) @Max(60_000) int outcomeMaxCharsPerResult,
                               @Min(2_000) @Max(200_000) int outcomeMaxCharsTotal) {}

        /**
         * Data-gap laps an ANALYSIS answer may request (spec A2). 0 disables replan entirely; 1 is
         * the current ceiling because {@code io.mrkuhne.mezo.feature.companion.service.ChatService
         * #pipelineAnswer} only implements a SINGLE replan lap — a value above 1 would validate but
         * do nothing beyond the first lap. A future multi-lap loop widens this cap alongside the
         * implementation.
         */
        public record Replan(@Min(0) @Max(1) int maxLaps) {}

        /**
         * S9.7 provenance (spec §6.6). {@code retentionDays} is the age past which the RESULT half
         * is NULLed — the ask half is kept forever.
         *
         * <p>No char caps here on purpose: the stored result text has ONE home
         * ({@code ai_message.tool_outcomes}) and therefore ONE budget, which lives with its more
         * demanding consumer at {@code mezo.companion.conversation.result-max-chars} /
         * {@code results-max-chars} (the conversation-history replay).
         */
        public record Provenance(
                @Min(1) int retentionDays,
                @NotBlank String cron) {
        }
    }
}
