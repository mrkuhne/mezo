package io.mrkuhne.mezo.feature.companion.memory.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.ConstructorBinding;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Atlas memória switch catalogue (mezo-r36n9.485, plans docs/superpowers/plans/2026-12-14-atlas-phase-1.md and
 * 2026-12-17-atlas-phase-2.md, 2026-12-19-atlas-phase-3.md, 2026-12-23-atlas-phase-4.md).
 *
 * <p>Every Atlas behaviour change ships dark: each switch defaults to {@code false} in application.yml and production
 * flips one only with the owner's named OK. A slice adds readers of its switch; it never changes the default.
 */
@ConfigurationProperties(prefix = "mezo.companion.atlas")
public record AtlasMemoryProperties(
        /** 1.2 — one current-fact rule (not deleted, not superseded, valid on the owner's today) in every reader. */
        boolean currentRule,
        /** 1.2 — the extractor may propose which current fact a correction replaces; acceptance supersedes it. */
        boolean supersedeOnCorrection,
        /** 1.3 — EN/quote-aware forget, scope question, propagation to derived copies, semantic veto, history hiding. */
        boolean forgetV2,
        /** 1.4 — memory-derived prompt blocks rendered inside one data fence with provenance labels. */
        boolean trustFence,
        /** 1.4 — fact and person extraction see only the user's own words, never Boop's reply. */
        boolean userOnlyEvidence,
        /** 1.4 — personal-record and conversation tools apply the prompt's visibility rules. */
        boolean toolParity,
        /** 2.1 — schema'd extraction (subject, modality, quote, time, sensitivity, topic, confidence) gated in code. */
        boolean structuredExtraction,
        /** 2.2 — one code-decided action per candidate (needs structured-extraction; off without it). */
        boolean decisionEngine,
        /** 2.4 — per-turn memory work (fact + person extraction, forget propagation) through durable memory_job rows. */
        boolean durableJobs,
        /** 2.3 — the risk policy persists the safest new facts by itself, visible and revocable (needs decision-engine). */
        boolean autoLearn,
        /** 2.3 — „jegyezd meg” / "remember that" persists the turn's own facts (needs structured-extraction). */
        boolean explicitRemember,
        /** 3.1 — one code-built picture of the user replaces the facts-always dump (the background and the dossier keep
         *  their own blocks; the picture reads them so the chat does not say a thing twice). */
        boolean userModel,
        /** 3.2 — background work acts on change: summaries follow late data, the merge asks only about a changed
         *  group, an ended fact is retired from the derived copies, no background write overrules a newer user change. */
        boolean backgroundSynthesis,
        /** 3.3 — a fact's earlier versions in the fact API, the history tool and the „Nemrég változott” lines of the
         *  picture (the lines need user-model; recording the versions is not behind this switch). */
        boolean changeHistory,
        /** 4.1 — how much of the past one question gets (its depth), one character budget over the whole request, no
         *  line said twice across blocks, and a text-free manifest of what the answer was given. */
        boolean contextBudget,
        /** 4.2 — a named period bounds the episodic search, a replaced value of an old turn is ranked last, and the
         *  question's topic is a small ranking term. */
        boolean queryIntent,
        /** 4.2 — a health, relationship or special memory reaches the model only when the owner's words open its area. */
        boolean sensitivityGate,
        /** 4.4 — the memory search ranks first and checks visibility only on the best hits, the question's embedding
         *  starts with the turn, the embedding connection stays warm, and the chat recall runs without the graph and
         *  the reranker. */
        boolean fastRecall,
        /** 1.3 — cosine from which a new memory counts as a paraphrase of a forgotten one (read only with forget-v2). */
        @DefaultValue("0.88") double forgetVetoSimilarity,
        /** 2.2 — cosine from which a candidate is the SAME as a neighbour without asking the model. */
        @DefaultValue("0.93") double decisionSameSimilarity,
        /** 2.2 — cosine from which (up to the same-threshold) a neighbour is ambiguous and the relation call labels it. */
        @DefaultValue("0.80") double decisionAmbiguousSimilarity,
        /** 4.5 — cosine from which (up to the forget veto) a new memory is close to a forgotten one: kept, but the turn
         *  learns nothing without a yes (read only with forget-v2). */
        @DefaultValue("0.65") double vetoNearSimilarity,
        /** 4.5 — something he just said is never dropped as a paraphrase of a forgotten fact when their numbers or
         *  negation differ („actually X, not Y”): it counts as close to it instead (read only with forget-v2). */
        @DefaultValue("false") boolean vetoConflictGuard,
        /** 3.1 — the picture's budgets (read only with user-model). */
        @DefaultValue UserModelBudget userModelBudget,
        /** 3.2 — the synthesis bounds (read only with background-synthesis). */
        @DefaultValue SynthesisBudget synthesisBudget,
        /** 3.3 — the bounds of the „Nemrég változott” lines (read only with change-history). */
        @DefaultValue HistoryBudget historyBudget,
        /** 4.1 — the request's budgets (read only with context-budget). */
        @DefaultValue ContextLimits contextLimits,
        /** 5.2b — a memory is written straight to {@code memory_item} + {@code memory_vector}; the legacy table
         *  {@code memory_embedding} gets no new row. Near the end on purpose: see the second constructor. */
        boolean singleStore,
        /** mezo-r36n9.485.50 — the word search scores a bounded number of memories (those sharing the most words) and looks
         *  for similar words over every memory only when none is found; only that rare case still grows with the memory. */
        boolean boundedWordSearch,
        /** mezo-r36n9.485.24 — a forget also hides the turns that only restated the thing, resumes a rewrite that failed
         *  and can be taken back by „jegyezd meg” (read only with forget-v2). */
        boolean forgetComplete,
        /** mezo-r36n9.485.25 — a proposal that contradicts a known fact replaces it on „Igen” (or stands beside it on
         *  „Mindkettő igaz”), and an ended fact can be made current again. */
        boolean settleConflicts) {

    @ConstructorBinding
    public AtlasMemoryProperties {
    }

    /**
     * The shape before {@code single-store} (5.2b), {@code bounded-word-search}, {@code forget-complete} and {@code settle-conflicts}, all off: every caller written
     * before them keeps compiling and keeps meaning what it meant. Goes with the switch in 5.2c.
     */
    public AtlasMemoryProperties(
            boolean currentRule, boolean supersedeOnCorrection, boolean forgetV2, boolean trustFence,
            boolean userOnlyEvidence, boolean toolParity, boolean structuredExtraction, boolean decisionEngine,
            boolean durableJobs, boolean autoLearn, boolean explicitRemember, boolean userModel,
            boolean backgroundSynthesis, boolean changeHistory, boolean contextBudget, boolean queryIntent,
            boolean sensitivityGate, boolean fastRecall, double forgetVetoSimilarity, double decisionSameSimilarity,
            double decisionAmbiguousSimilarity, double vetoNearSimilarity, boolean vetoConflictGuard,
            UserModelBudget userModelBudget, SynthesisBudget synthesisBudget, HistoryBudget historyBudget,
            ContextLimits contextLimits) {
        this(currentRule, supersedeOnCorrection, forgetV2, trustFence, userOnlyEvidence, toolParity,
                structuredExtraction, decisionEngine, durableJobs, autoLearn, explicitRemember, userModel,
                backgroundSynthesis, changeHistory, contextBudget, queryIntent, sensitivityGate, fastRecall,
                forgetVetoSimilarity, decisionSameSimilarity, decisionAmbiguousSimilarity, vetoNearSimilarity,
                vetoConflictGuard, userModelBudget, synthesisBudget, historyBudget, contextLimits, false, false, false, false);
    }

    /**
     * 4.1 budgets, in characters (about 3 per token). An ordinary question gets at most {@code recallItems} memories,
     * the first {@code recallFullItems} whole and the rest cut to {@code recallShortChars}, within {@code recallChars};
     * a broad one keeps the recall's own cap. {@code personalChars} / {@code personalCharsWide} bound everything
     * personal in the prompt; {@code totalChars} bounds the whole request without the tool schemas, and the last
     * {@code keepMessages} messages are never trimmed for it.
     */
    public record ContextLimits(
            @DefaultValue("20") int recallItems,
            @DefaultValue("8") int recallFullItems,
            @DefaultValue("220") int recallShortChars,
            @DefaultValue("10500") int recallChars,
            @DefaultValue("36000") int personalChars,
            @DefaultValue("56000") int personalCharsWide,
            @DefaultValue("120000") int totalChars,
            @DefaultValue("10") int keepMessages) {
        public static final ContextLimits DEFAULTS =
                new ContextLimits(20, 8, 220, 10_500, 36_000, 56_000, 120_000, 10);
    }

    /** 3.3 bounds: how many days back a change counts as recent for the picture, and how many such lines it may carry. */
    public record HistoryBudget(
            @DefaultValue("60") int recentDays,
            @DefaultValue("3") int recentLines) {
        public static final HistoryBudget DEFAULTS = new HistoryBudget(60, 3);
    }

    /**
     * 3.1 budgets: characters of the compact fact part, how many of Atlas's own observations it may carry, characters
     * of the per-question domain detail, and how many facts outside the prompt the chat recall may bring back.
     */
    public record UserModelBudget(
            @DefaultValue("6000") int compactChars,
            @DefaultValue("12") int observations,
            @DefaultValue("2500") int detailChars,
            @DefaultValue("4") int recallFacts) {
        public static final UserModelBudget DEFAULTS = new UserModelBudget(6000, 12, 2500, 4);
    }

    /**
     * 3.2 bounds: how many past days the nightly pass checks for late data, how many summaries it may rewrite per user
     * and night (the rest waits for the next night), and after how many days without re-detection one of Atlas's own
     * observations counts as an older one (ranked last in the picture).
     */
    public record SynthesisBudget(
            @DefaultValue("14") int refreshDays,
            @DefaultValue("5") int refreshPerNight,
            @DefaultValue("90") int observationStaleDays) {
        public static final SynthesisBudget DEFAULTS = new SynthesisBudget(14, 5, 90);
    }

    /** 2.2: the decision engine runs only on structured candidates — a switch whose prerequisite is off is off. */
    public boolean decisionEngineActive() {
        return decisionEngine && structuredExtraction;
    }

    /**
     * 2.3: auto-learning acts only on decision-engine verdicts, and only with the forget-v2 paraphrase guard (a
     * forgotten fact restated in other words must never come back without a yes) — without either it is off.
     */
    public boolean autoLearnActive() {
        return autoLearn && decisionEngineActive() && forgetV2;
    }

    /** mezo-r36n9.485.24: completes the 1.3 forget — without {@code forget-v2} it is off. */
    public boolean forgetCompleteActive() {
        return forgetComplete && forgetV2;
    }

    /** 2.3: „jegyezd meg” needs the structured gate (subject self, asserted) — without it it is off. */
    public boolean explicitRememberActive() {
        return explicitRemember && structuredExtraction;
    }
}
