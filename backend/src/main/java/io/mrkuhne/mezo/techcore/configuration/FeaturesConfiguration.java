package io.mrkuhne.mezo.techcore.configuration;

import lombok.AccessLevel;
import lombok.NoArgsConstructor;

/** Central registry of feature-switch property keys (consumed via @ConditionalOnProperty). */
@NoArgsConstructor(access = AccessLevel.PRIVATE)
public class FeaturesConfiguration {
    public static final String CHARACTER_COUNCIL_JOB_SWITCH = "mezo.techcore.cron.character-council-job.enabled";

    /** The Szakértők daily step (mezo-r36n9.362): close experiments, expire offers, propose (schedule: mezo.character.szakertok.cron). */
    public static final String SZAKERTOK_JOB_SWITCH = "mezo.techcore.cron.szakertok-job.enabled";

    /**
     * Boop Pénz L6 news digest (mezo-r36n9.104): the twice-daily poll (quotes + feeds + one digest per user). Needs
     * {@link #PENZ_NEWS_JOB_SWITCH} too; the GET / refresh endpoints exist either way.
     */
    public static final String PENZ_NEWS_SWITCH = "mezo.penz.news.enabled";

    /** Boop Levél (mezo-r36n9.38): the mail feature (cipher, store, service, controller). */
    public static final String MAIL_SWITCH = "mezo.mail.enabled";

    /** The mail morning-post cron bean (schedule: {@code mezo.mail.cron}); also needs {@link #MAIL_SWITCH}. */
    public static final String MAIL_JOB_SWITCH = "mezo.techcore.cron.mail-job.enabled";

    /** The {@code PenzNewsJob} cron bean (schedule: {@code mezo.penz.news.cron}). */
    public static final String PENZ_NEWS_JOB_SWITCH = "mezo.techcore.cron.penz-news-job.enabled";

    /**
     * Spring's scheduling INFRASTRUCTURE ({@code @EnableScheduling}) — one level above the
     * per-job {@code mezo.techcore.cron.*} switches: those gate whether a job BEAN exists, this
     * gates whether a scheduler thread exists to fire it. True in production; false in the test
     * profile, where a real tick racing {@code ResetDatabase}'s TRUNCATE deadlocks Postgres
     * (mezo-peh4 / mezo-v73w).
     */
    public static final String SCHEDULING_SWITCH = "mezo.techcore.scheduling.enabled";

    /** Phase-3 companion (LLM chat + AI memory). Gates every CompanionLlm bean (ADR 0008). */
    public static final String COMPANION_SWITCH = "mezo.feature.companion.enabled";

    /** V1.2 post-turn fact extraction — sub-switch of companion; gates ONLY the async listener. */
    public static final String COMPANION_EXTRACTION_SWITCH = "mezo.companion.extraction.enabled";

    /** S8 (mezo-d6ivw.12) — deterministic people recall in the chat: names in the user message →
     *  an [Emberek] block of just those people + an "Emlékszem" disclosure. Off ⇒ the PeopleRecall
     *  bean is absent and the turn assembles exactly as before (fail-open either way). */
    public static final String COMPANION_PEOPLE_RECALL_SWITCH = "mezo.companion.people-recall.enabled";

    /** V1.3 advisor chain (clinical + verdict + retry/degraded) — sub-switch of companion. */
    public static final String COMPANION_ADVISORS_SWITCH = "mezo.companion.advisors.enabled";

    /** V2.2 post-turn chat embedding — sub-switch of companion; gates ONLY the async listener. */
    public static final String COMPANION_EMBED_TURNS_SWITCH = "mezo.companion.embedding.embed-chat-turns";

    /** Shared-memory offline generation backfill; off removes only the scheduled job. */
    public static final String MEMORY_REEMBEDDING_JOB_SWITCH =
            "mezo.companion.memory-platform.reembedding.enabled";

    /** V2.2 nightly daily-summary job (the app's first cron) — techcore cron zone. */
    public static final String DAILY_SUMMARY_JOB_SWITCH = "mezo.techcore.cron.daily-summary-job.enabled";

    /** A napom S1: nightly day-review pre-warm; off = the DayReviewWarmupJob bean does not exist. */
    public static final String DAY_REVIEW_WARMUP_JOB_SWITCH = "mezo.techcore.cron.day-review-warmup-job.enabled";

    /** Karakter nightly observation pass (mezo-1gim.3) — the expert-team cron (spec §6). */
    public static final String CHARACTER_REPLY_JOB_SWITCH = "mezo.techcore.cron.character-reply-job.enabled";
    public static final String CHARACTER_OBSERVATION_JOB_SWITCH =
            "mezo.techcore.cron.character-observation-job.enabled";

    /** "Most ne tanulj" (mezo-rrjxe): the sweep that ends timed learning pauses and sends the 3-day reminder
     *  (schedule: mezo.techcore.cron.learning-pause-expiry-job.cron). Off => the bean does not exist; reads
     *  stay correct either way because every gate computes the interval end itself. */
    public static final String LEARNING_PAUSE_EXPIRY_JOB_SWITCH =
            "mezo.techcore.cron.learning-pause-expiry-job.enabled";

    /** Csapatfal Act III team chat expiry sweep (mezo-a9bo7.21) — techcore cron zone
     *  (schedule: mezo.character.team-chat.expiry-cron). Off ⇒ the TeamChatExpiryJob bean does
     *  not exist. */
    public static final String TEAM_CHAT_EXPIRY_JOB_SWITCH = "mezo.techcore.cron.team-chat-expiry-job.enabled";

    /** Csapatfal érettség-görbe (mezo-a9bo7.11) — nightly per-dimension maturity snapshot
     *  (schedule: mezo.character.maturity.cron). Off ⇒ the CharacterMaturityJob bean does not exist;
     *  the history read keeps working (it needs only CHARACTER_SWITCH). */
    public static final String CHARACTER_MATURITY_JOB_SWITCH =
            "mezo.techcore.cron.character-maturity-job.enabled";

    /** Karakter weekly konzílium pass (mezo-1gim.5) — the Sunday-evening cron (spec §6). */
    public static final String CHARACTER_CONFERENCE_JOB_SWITCH =
            "mezo.techcore.cron.character-conference-job.enabled";

    /** Karakter monthly deep-read konzílium pass (Karakter S4, mezo-1gim.6) — the month's first
     *  Sunday-evening cron (guarded in code by {@code CharacterMonthlyJob#isDeepReadDay}). */
    public static final String CHARACTER_MONTHLY_JOB_SWITCH =
            "mezo.techcore.cron.character-monthly-job.enabled";

    /** V3.1 nightly statistical pattern-detection job — techcore cron zone. */
    public static final String PATTERN_DETECTION_JOB_SWITCH = "mezo.techcore.cron.pattern-detection-job.enabled";

    /** Phase 5 W4.2 (mezo-b3pp.16) nightly feedback-rollup job — techcore cron zone. */
    public static final String FEEDBACK_LEARNING_JOB_SWITCH = "mezo.techcore.cron.feedback-learning-job.enabled";

    /** W5.1 (mezo-b3pp.18): hourly composite-flag sweep; off ⇒ the FlagSweepJob bean does not exist. */
    public static final String FLAG_SWEEP_JOB_SWITCH = "mezo.techcore.cron.flag-sweep-job.enabled";

    /** Phase 5 W4.3 (mezo-b3pp.17) weekly profile assembler job — techcore cron zone. Off ⇒ the
     *  ProfileAssemblerJob bean does not exist, AND the W5.3 quarterly job skips its own phase-2
     *  profile rebuild (it reads this switch by that bean's presence — see {@link
     *  #QUARTERLY_REVIEW_JOB_SWITCH}), so an archived "Rólad tanultam" node stays archived. */
    public static final String PROFILE_ASSEMBLER_JOB_SWITCH = "mezo.techcore.cron.profile-assembler-job.enabled";

    /** Reflexió (bd mezo-eq85) — sub-switch of companion; off ⇒ no text-signal extraction, no
     *  TEXT_* series data, none of the epic's later beans exist. */
    public static final String REFLECTION_SWITCH = "mezo.companion.reflection.enabled";

    /** Reflexió nightly pass (bd mezo-eq85, schedule: mezo.companion.reflection.cron) — techcore
     *  cron zone; off ⇒ the ReflectionJob bean does not exist (the services stay callable). */
    public static final String REFLECTION_JOB_SWITCH = "mezo.techcore.cron.reflection-job.enabled";

    /** Envelope S2 (mezo-d6ivw.2) Task 5: quarterly knowledge re-check (schedule:
     *  mezo.companion.reflection.recheck-cron) — techcore cron zone; off ⇒ the KnowledgeRecheckJob
     *  bean does not exist (KnowledgeRecheckService stays callable). */
    public static final String KNOWLEDGE_RECHECK_JOB_SWITCH =
            "mezo.techcore.cron.knowledge-recheck-job.enabled";

    /** S9 (mezo-d6ivw.10) weekly fact merge (schedule: mezo.companion.fact-merge.cron) — techcore
     *  cron zone; off ⇒ the FactMergeJob bean does not exist (FactMergeService stays callable). */
    public static final String FACT_MERGE_JOB_SWITCH =
            "mezo.techcore.cron.fact-merge-job.enabled";

    /** Fuel P6 pantry import (OpenFoodFacts lookup + import endpoints). Gates OffClient + PantryImportController. */
    public static final String PANTRY_IMPORT_SWITCH = "mezo.feature.pantry-import.enabled";

    /** Fuel URL-scrape import (mezo-8vum) — LLM extraction; independent of pantry-import (OFF). */
    public static final String PANTRY_SCRAPE_SWITCH = "mezo.feature.pantry-scrape.enabled";

    /** Fuel photo import (mezo-d8tr) — nutrition-label photo -> LLM draft; independent of scrape. */
    public static final String PANTRY_PHOTO_SWITCH = "mezo.feature.pantry-photo.enabled";

    /** AI meal logging (text/photo -> LLM draft). Independent of the companion chat switch. */
    public static final String MEAL_AI_LOG_SWITCH = "mezo.feature.meal-ai-log.enabled";

    /** Recipe AI template breakdown prose (mezo-bw3y): gates ONLY the LLM prose enrichment — the
     *  deterministic GET /api/recipe/{id}/breakdown envelope stays on regardless. Prose additionally
     *  needs COMPANION_SWITCH (the port adapter lives there). */
    public static final String RECIPE_AI_SCORE_SWITCH = "mezo.feature.recipe-ai-score.enabled";

    /** Receptműhely AI turn endpoint (mezo-92pb) — off: POST /api/recipe/workshop/turn is gone
     *  (controller bean absent); LLM availability additionally needs COMPANION_SWITCH
     *  (the RecipeWorkshopLlm adapter lives there). */
    public static final String RECIPE_WORKSHOP_SWITCH = "mezo.feature.recipe-workshop.enabled";

    /** Recipe import from a URL, photo or pasted text (Boop B4): off => the controller bean is gone
     *  (404). A page's own structured recipe needs no AI; every AI read additionally needs
     *  COMPANION_SWITCH (the adapter lives there), and the URL fetch needs PANTRY_SCRAPE_SWITCH
     *  (the SSRF-guarded WebPageClient) — a missing piece degrades to a clean 503. */
    public static final String RECIPE_IMPORT_SWITCH = "mezo.feature.recipe-import.enabled";

    /** „Ezt főztem" (mezo-r36n9.63): a recipe draft from what was said / typed / photographed, matched
     *  to the pantry. Off => the controller bean is gone. The capture read needs COMPANION_SWITCH (the
     *  RecipeCookedLlm adapter lives there) — without it the operation answers a clean 503. */
    public static final String RECIPE_COOKED_SWITCH = "mezo.feature.recipe-cooked.enabled";

    /** The one-tap pantry quick-add (mezo-r36n9.63): off => the controller bean is gone (404). Binding
     *  an existing shared food needs no AI; estimating a missing one additionally needs
     *  COMPANION_SWITCH (the PantryEstimateLlm adapter lives there) — without it that step is a 503. */
    public static final String PANTRY_QUICK_ADD_SWITCH = "mezo.feature.pantry-quick-add.enabled";

    /** Meal coach verdicts (mezo-mr4n): gates ONLY the LLM prose over a logged meal's score — the
     *  deterministic score and its breakdown stay on regardless. Verdicts additionally need
     *  COMPANION_SWITCH (the MealCoachLlm adapter lives there). */
    public static final String MEAL_COACH_SWITCH = "mezo.feature.meal-coach.enabled";

    /** Day-review prose (mezo-jcpt.4): gates ONLY the LLM narrative over a closed day's
     *  deterministic 6-dimension evaluation — the evaluation itself stays on regardless. The prose
     *  additionally needs COMPANION_SWITCH (the DayReviewLlm adapter lives there). Off ⇒ the day
     *  evaluation endpoint still answers 200 with every dimension and an EMPTY narrative. */
    public static final String DAY_REVIEW_SWITCH = "mezo.feature.day-review.enabled";

    /** Proactive layer (mezo-h4wp) — companion-feed + weekly prose + predictions.
     *  Every proactive bean conditions on BOTH this AND COMPANION_SWITCH (the generators call the
     *  CompanionLlm port, whose beans only exist when the companion is on). */
    public static final String CONTEXTUAL_FEED_SWITCH = "mezo.feature.contextual-feed.enabled";

    public static final String PROACTIVE_SWITCH = "mezo.feature.proactive.enabled";

    /** Karakter dossier (mezo-1gim) — dimensions/claims/observations/conferences + reads.
     *  LLM-calling character beans (Slice 2+) additionally require {@link #COMPANION_SWITCH}. */
    public static final String CHARACTER_SWITCH = "mezo.feature.character.enabled";

    /** Esti kiadás (mezo-a9bo7 H1, csapatfal) — a napi csapat-üzenőfal összefoglaló. Off ⇒ the
     *  TeamEditionService bean does not exist; CharacterCouncilJob consumes it via
     *  ObjectProvider#ifAvailable, so the nightly council pass is unaffected. Array-AND'ed with
     *  {@link #CHARACTER_SWITCH} and {@link #COMPANION_SWITCH} (the collector reads companion/
     *  proactive sources). */
    public static final String TEAM_EDITION_SWITCH = "mezo.feature.team-edition.enabled";

    /** Csapatfal Act III (mezo-a9bo7.21) — the all-day team chat engine (TeamChatService, its
     *  flag raise/clear listener and the expiry job). Off ⇒ none of those beans exist. Array-AND'ed
     *  with {@link #CHARACTER_SWITCH}, {@link #COMPANION_SWITCH}, {@link #PROACTIVE_SWITCH} and
     *  {@link #INTERVENTION_SWITCH} (it consumes InterventionService.pick). */
    public static final String TEAM_CHAT_SWITCH = "mezo.feature.team-chat.enabled";

    /** Companion-feed morning/midday/evening crons (mezo-gst9) — techcore cron zone
     *  (schedules: mezo.proactive.feed.*-cron). */
    public static final String FEED_JOB_SWITCH = "mezo.techcore.cron.feed-job.enabled";

    /** Companion-feed event reactions (mezo-gst9 task 9) — the sleep/weight reaction cards that
     *  CompanionMessageEventListener writes after a sleep or weight log. Off ⇒ that listener bean
     *  does not exist (no LLM call on a log). Separate from {@link #FEED_JOB_SWITCH} because the
     *  trigger is an iPhone write, not a cron; off since the web retirement (mezo-r36n9.97.8),
     *  when the feed lost its only screen. */
    public static final String FEED_REACTIONS_SWITCH = "mezo.feature.feed-reactions.enabled";

    /** W1 Monday weekly-suggestion job — techcore cron zone (schedule: mezo.proactive.weekly.cron). */
    public static final String WEEKLY_SUGGESTION_JOB_SWITCH = "mezo.techcore.cron.weekly-suggestion-job.enabled";

    /** Monday weekly-review job (mezo-p2tr) — techcore cron zone
     *  (schedule: mezo.proactive.weekly-review.cron); generates the JUST-FINISHED week's review,
     *  unlike the forward-looking {@link #WEEKLY_SUGGESTION_JOB_SWITCH}. */
    public static final String WEEKLY_REVIEW_JOB_SWITCH = "mezo.techcore.cron.weekly-review-job.enabled";

    /** W2 Sunday memoir job — techcore cron zone (schedule: mezo.proactive.memoir.cron). */
    public static final String MEMOIR_JOB_SWITCH = "mezo.techcore.cron.memoir-job.enabled";

    /** P1 prediction generation + validation crons — techcore cron zone (schedules: mezo.proactive.prediction.*). */
    public static final String PREDICTION_JOB_SWITCH = "mezo.techcore.cron.prediction-job.enabled";

    /** P2 experiment proposal + outcome crons — techcore cron zone (schedules: mezo.proactive.experiment.*). */
    public static final String EXPERIMENT_JOB_SWITCH = "mezo.techcore.cron.experiment-job.enabled";

    /** Workout challenges daily outcome-eval cron — techcore cron zone (schedule: mezo.proactive.challenge.outcome-cron). */
    public static final String CHALLENGE_JOB_SWITCH = "mezo.techcore.cron.challenge-job.enabled";

    /** Hypertrophy Drive — pre-populated prescribed sets + dynamic weight/rep recommendation. */
    public static final String HYPERTROPHY_DRIVE_SWITCH = "mezo.feature.hypertrophy-drive.enabled";

    /** Volume progression (Plan 2 Phase A) — weekly per-muscle set-volume rollover + deload/grind logic. */
    public static final String VOLUME_PROGRESSION_SWITCH = "mezo.feature.volume-progression.enabled";

    /** Fix zárás (closing block) — configured closing exercises (mezo.closing-block) lazily
     *  ensured at the END of every template gym day of the active meso on GET /workouts/today. */
    public static final String CLOSING_BLOCK_SWITCH = "mezo.feature.closing-block.enabled";

    /** Habit engine (morning/evening routine chains, mezo-d1jb). Gates /api/habit + services. */
    public static final String HABIT_SWITCH = "mezo.feature.habit.enabled";

    /** Nightly habit close cron (end-of-day + next-day metrics) — schedule: mezo.habit.close-cron. */
    public static final String HABIT_JOB_SWITCH = "mezo.techcore.cron.habit-job.enabled";

    /** AI habit suggester (mezo-n5e9.3, ADR 0019) — gates ONLY the propose-only smart-model
     *  suggestion endpoint; existing habit CRUD/day/summary stays on regardless. {@code
     *  HabitAiService} itself conditions on {@link #HABIT_SWITCH} (same bean lifecycle as the
     *  controller it's wired into); the companion-side adapter additionally needs both this AND
     *  COMPANION_SWITCH (array-AND'ed exactly like STACK_PLACEMENT_LLM_SWITCH/COMPANION_SWITCH);
     *  off/absent on either degrades the endpoint to a clean 503. */
    public static final String HABIT_AI_SUGGEST_SWITCH = "mezo.feature.habit-ai-suggest.enabled";

    /** Daily intention (creed + foci + reflection, mezo-a686). Gates /api/intention + services. */
    public static final String INTENTION_SWITCH = "mezo.feature.intention.enabled";

    /** Napzárás closing ritual (bd mezo-hvmx) — off ⇒ the /api/ritual surface 404s, no ritual beans exist. */
    public static final String RITUAL_SWITCH = "mezo.feature.ritual.enabled";

    /** Sleep goal + day-anchor (mezo-dbsr). Gates /api/sleep/goal + SleepGoalService (the anchor resolver stays on). */
    public static final String SLEEP_GOAL_SWITCH = "mezo.feature.sleep-goal.enabled";

    /** Sleep screenshot ingestion (mezo-66ab) — Sleep Cycle screenshot -> LLM-vision draft. */
    public static final String SLEEP_SHOT_SWITCH = "mezo.feature.sleep-shot.enabled";

    /** Fuel planner settings (mezo-53su) — eating cadence + caffeine cutoff singleton. Gates /api/fuel/settings (the caffeine resolver stays on). */
    public static final String FUEL_SETTINGS_SWITCH = "mezo.feature.fuel-settings.enabled";

    /** Diet preferences (Diet Plan slice 1) — macro split + protein tier + water/fiber singleton.
     *  Gates /api/diet/settings (the DietPreferencesResolver stays on — the engine always resolves). */
    public static final String DIET_SETTINGS_SWITCH = "mezo.feature.diet-settings.enabled";

    /** Stack placement LLM fallback (mezo-vx9v) — gates ONLY the LLM placement fallback for
     *  unknown supplements; the deterministic rule table runs regardless. The adapter bean
     *  additionally needs COMPANION_SWITCH (both condition the same bean, array-AND'ed);
     *  off/absent on either degrades placement to the
     *  deterministic 'fallback' zone. */
    public static final String STACK_PLACEMENT_LLM_SWITCH = "mezo.feature.stack-placement-llm.enabled";

    /** Slot-plan AI evaluate endpoint (mezo-7102) — gates ONLY the stateless, auth-gated-only
     *  "judge my split" LLM call over a meal-slot template (nothing persisted). The adapter bean
     *  additionally needs COMPANION_SWITCH (both condition the same bean, array-AND'ed exactly
     *  like STACK_PLACEMENT_LLM_SWITCH/COMPANION_SWITCH); off/absent on either degrades the
     *  endpoint to a clean 503. */
    public static final String SLOT_TEMPLATE_AI_SWITCH = "mezo.feature.slot-template-ai.enabled";


    /** LLM call audit log (bd mezo-2zyu) — off ⇒ the injected LlmCallRecorder is the no-op, so no
     *  adapter can publish an audit event and no llm_log_history row is ever written. */
    public static final String LLM_LOG_SWITCH = "mezo.feature.llm-log.enabled";

    /** mezo-1y3p LLM-log payload retention cron — off ⇒ the LlmLogRetentionJob bean does not exist.
     *  Deliberately independent of {@link #LLM_LOG_SWITCH}: payload already on disk keeps aging
     *  even while recording is off. */
    public static final String LLM_LOG_RETENTION_JOB_SWITCH =
        "mezo.techcore.cron.llm-log-retention-job.enabled";

    /** mezo-oou9: retrieval-audit physical-purge cron — was gated ONLY by {@link #COMPANION_SWITCH}
     *  with no independent kill-switch (a test-infra gap the ResetDatabase-vs-async audit surfaced).
     *  Off ⇒ the MemoryRetrievalRetentionJob bean does not exist (audit rows keep aging past their
     *  retention window; nothing else changes). */
    public static final String MEMORY_RETRIEVAL_RETENTION_JOB_SWITCH =
        "mezo.techcore.cron.memory-retrieval-retention-job.enabled";

    /** S9.7 provenance retention cron (mezo-rj214.7) — off ⇒ the ProvenanceRetentionJob bean does
     *  not exist (the RESULT half of ai_message.tool_outcomes keeps aging past 90 days; the ASK
     *  half, tool_calls, is never touched by this job regardless). Array-AND'ed with
     *  {@link #COMPANION_SWITCH} exactly like {@link #MEMORY_RETRIEVAL_RETENTION_JOB_SWITCH}. */
    public static final String COMPANION_PROVENANCE_RETENTION_JOB_SWITCH =
        "mezo.techcore.cron.companion-provenance-retention-job.enabled";

    /** Meso end-of-run AI evaluation (mezo-meyc.3) — gates {@code MesoReviewGate}, the marker
     *  {@code MesocycleReportService.getReport} reads for {@code aiEvalEnabled}; off ⇒ the FE hides
     *  the AI section and never polls a {@code pending} that will never resolve. The real generator
     *  (companion, task 15) additionally needs COMPANION_SWITCH (it calls the CompanionLlm port). */
    public static final String MESO_REVIEW_SWITCH = "mezo.feature.meso-review.enabled";

    /** Meso plan generator — Gemini exercise pick on POST /api/train/meso-plans/generate. Off → deterministic filler only. */
    public static final String MESO_PLAN_AI_SWITCH = "mezo.feature.meso-plan-ai.enabled";

    /** Technique AI refinement (T4, mezo-r36n9.82) — the model may move techniques / the challenge inside the
     *  planner's frame on a pending manual weekly review; needs COMPANION_SWITCH too (the adapter lives there).
     *  Off → the deterministic planner's lines stand. */
    public static final String TECHNIQUE_AI_SWITCH = "mezo.feature.technique-ai.enabled";

    /** Életjel-ring day-close (mezo-dhzk) — off ⇒ the /api/needs surface 404s and no needs beans exist. */
    public static final String NEEDS_SWITCH = "mezo.feature.needs.enabled";

    /** Életcél-rendszer (bd mezo-iizd) — off ⇒ /api/life-goals 404s; the gated beans (controller,
     *  services, jobs, signal sources) are absent, while SignalCatalog, LifeGoalMapper and
     *  LifeGoalTemplateProposer remain as ungated, stateless components. */
    public static final String LIFEGOAL_SWITCH = "mezo.feature.lifegoal.enabled";

    /** Nightly life-goal evaluation cron (mezo-iizd.6) — schedule: mezo.lifegoal.eval-cron;
     *  off ⇒ the LifeGoalEvalJob bean does not exist (manual POST /{id}/evaluate stays on). */
    public static final String LIFE_GOAL_EVAL_JOB_SWITCH = "mezo.techcore.cron.life-goal-eval-job.enabled";

    /** AI pillar proposal for life goals (propose-only, ADR 0019) — off ⇒ the template proposer answers. */
    public static final String LIFEGOAL_AI_PROPOSE_SWITCH = "mezo.feature.lifegoal-ai-propose.enabled";

    /** In-app notification feed + bell (bd mezo-gzhp) — off ⇒ no feed beans, /api/notification/feed 404s, producers' emits no-op through AppNotificationEmitter. */
    public static final String NOTIFICATION_FEED_SWITCH = "mezo.feature.notification-feed.enabled";

    /** Phase 5 W1.1 journal (bd mezo-b3pp.1) — off ⇒ the /api/journal surface 404s and no journal
     *  beans exist. */
    public static final String JOURNAL_SWITCH = "mezo.feature.journal.enabled";

    /** Phase 5 W2.1 knowledge graph (bd mezo-b3pp.6) — off ⇒ no graph beans exist, the graph API
     *  404s, and every graph hook elsewhere (W3.1 [Összefüggések] block, W4.2 reinforcement,
     *  RECOVERY profile input) stays silently absent. */
    public static final String KNOWLEDGE_GRAPH_SWITCH = "mezo.feature.knowledge-graph.enabled";

    /** Phase 5 W3.2 (mezo-b3pp.13) consolidation ladder cron (weekly + monthly rungs). */
    public static final String CONSOLIDATION_JOB_SWITCH = "mezo.techcore.cron.consolidation-job.enabled";

    /** Phase 5 W2.5 (mezo-b3pp.10) nightly graph-maintenance job — techcore cron zone. */
    public static final String GRAPH_MAINTENANCE_JOB_SWITCH =
        "mezo.techcore.cron.graph-maintenance-job.enabled";

    /** Phase 5 W5.3 (mezo-b3pp.20) quarterly deep pass — techcore cron zone. Off ⇒ the
     *  QuarterlyReviewJob bean does not exist; no season candidates, no quarterly profile rerun
     *  (the WEEKLY profile job is independent and keeps running).
     *
     *  <p>The other direction holds too, and is NOT symmetric: with this switch ON but {@link
     *  #PROFILE_ASSEMBLER_JOB_SWITCH} OFF, the quarterly job still proposes season candidates
     *  (phase 1) but skips its profile rebuild (phase 2) — it reads that switch by ProfileAssemblerJob
     *  bean presence, so switching the profile off is never silently undone four times a year. */
    public static final String QUARTERLY_REVIEW_JOB_SWITCH =
        "mezo.techcore.cron.quarterly-review-job.enabled";

    /** W5.2 JITAI-lite interventions (bd mezo-b3pp.19) — flag-raise → config-library feed card
     *  (+ optional push). Off ⇒ no InterventionService/listener beans: flags keep logging
     *  (W5.1 is independent), but nothing is ever delivered. Needs COMPANION_SWITCH and
     *  PROACTIVE_SWITCH too (the card is a companion_message row). */
    public static final String INTERVENTION_SWITCH = "mezo.feature.intervention.enabled";

    /** Advice-card retirement (Csapatfal Act III, mezo-a9bo7.24) — the W5.2/S4 daily advice card
     *  delivered on a flag raise. Off ⇒ no InterventionEventListener bean, so a raise never becomes
     *  a card; the team chat ({@link #TEAM_CHAT_SWITCH}) owns the teendő instead. The
     *  InterventionService itself stays (the team chat consumes its {@code pick}). Default
     *  {@code true}; prod flips it to {@code false} together with team-chat on. */
    public static final String ADVICE_CARD_SWITCH = "mezo.proactive.advice-card.enabled";

    /** S3 (bd mezo-d58h.3) daily setup-check pass — techcore cron zone (schedule:
     *  mezo.proactive.setup-checks.cron). Off ⇒ the SetupCheckJob bean does not exist (the
     *  FLAG_SWEEP_JOB_SWITCH precedent — SetupCheckService itself is unaffected, so a direct
     *  call still works). */
    public static final String SETUP_CHECK_JOB_SWITCH = "mezo.techcore.cron.setup-check-job.enabled";

    /** Emberek szekció (mezo-06o0) — az automata mention-detektálás rétege. Off ⇒ egyetlen
     *  detektáló listener-bean sem létezik; a kézi /api/people felület ettől függetlenül él. */
    public static final String PEOPLE_SWITCH = "mezo.feature.people.enabled";

    /** Learned workout-timing profile (mezo-dzbm) — off ⇒ no NEW profile learning ever happens.
     *  GET /api/train/timing-profile is ungated: for a user who has never learned anything, off
     *  reads as the config seeds (the cold-start response); for a user who already learned
     *  values before the switch was flipped off, those learned values keep being served
     *  (frozen, not reverted to seeds). Measurement (slice 1) is independent and keeps running
     *  either way. */
    public static final String TIMING_PROFILE_SWITCH = "mezo.feature.timing-profile.enabled";

    /** Monday adaptive-review job (diet-plan slice 5) — weekly_correction goal suggestions. */
    public static final String ADAPTIVE_REVIEW_JOB_SWITCH = "mezo.techcore.cron.adaptive-review-job.enabled";

    /** Boop's action cards in the chat (mezo-r36n9.407). Off ⇒ no ChatActionPort bean: the chat has no proposing
     *  tool, shows no card, and the confirm/undo endpoints do not exist. Needs COMPANION_SWITCH too. */
    public static final String CHAT_ACTIONS_SWITCH = "mezo.companion.actions.enabled";

    // ---- Atlas Intelligence (mezo-r36n9.420) — one switch per capability; key = mezo.feature.<name>.enabled ----

    /** Atlas core: the event log + preferences endpoints, the after-commit event listener. Off => no /api/atlas/events|inference-stats and no listener. */
    public static final String ATLAS_CORE_SWITCH = "mezo.feature.atlas-core.enabled";

    /** Atlas typed answers (blocks in chat, POST /api/atlas/views). */
    public static final String ATLAS_VIEW_SWITCH = "mezo.feature.atlas-view.enabled";

    /** Atlas living-interface state. */
    public static final String ATLAS_LIVING_SWITCH = "mezo.feature.atlas-living.enabled";

    /** Atlas adaptive dashboard decision. */
    public static final String ATLAS_DASHBOARD_SWITCH = "mezo.feature.atlas-dashboard.enabled";

    /** Atlas interaction contexts. */
    public static final String ATLAS_INTERACTION_SWITCH = "mezo.feature.atlas-interaction.enabled";

    /** Atlas digital-twin read model. */
    public static final String ATLAS_TWIN_SWITCH = "mezo.feature.atlas-twin.enabled";

    /** Atlas discoveries 2.0. */
    public static final String ATLAS_DISCOVERY_SWITCH = "mezo.feature.atlas-discovery.enabled";

    /** Atlas experiment life cycle. */
    public static final String ATLAS_EXPERIMENT_SWITCH = "mezo.feature.atlas-experiment.enabled";

    /** Atlas multi-step agent plans. */
    public static final String ATLAS_AGENT_PLAN_SWITCH = "mezo.feature.atlas-agent-plan.enabled";

    /** Atlas health-safety guard around every chat action handler. */
    public static final String ATLAS_SAFETY_GUARD_SWITCH = "mezo.feature.atlas-safety-guard.enabled";

    /** Atlas imports from images and documents (makes model calls; default off). */
    public static final String ATLAS_IMPORT_SWITCH = "mezo.feature.atlas-import.enabled";

    /** Atlas movement analysis from still frames (makes model calls, privacy; default off). */
    public static final String ATLAS_MOVEMENT_SWITCH = "mezo.feature.atlas-movement.enabled";

    /** Atlas period storyboard. */
    public static final String ATLAS_REVIEW_SWITCH = "mezo.feature.atlas-review.enabled";

    /** Model-written wording for reviews and discoveries (default off). */
    public static final String ATLAS_NARRATION_SWITCH = "mezo.feature.atlas-narration.enabled";
}
