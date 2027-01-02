package io.mrkuhne.mezo.feature.lifelog.ai;

import static io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Trigger.BACKGROUND;
import static io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Trigger.ON_READ;
import static io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Trigger.OWN_JOB;

import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Extraction;
import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Live;
import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.OnDemand;
import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Recomputed;
import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Rewrite;
import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Snapshot;
import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Trigger;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.Detail;
import io.mrkuhne.mezo.feature.lifelog.context.Window;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import java.util.Arrays;
import java.util.Collections;
import java.util.EnumSet;
import java.util.LinkedHashSet;
import java.util.Optional;
import java.util.Set;

/**
 * Every AI call of the app, and the only way to make one ({@code LlmCallContext.of}). A constant is one kind of text:
 * the label it is billed and configured under (feature + the operations it may use), what it sees of the owner's life
 * ({@link #profile()}) and how it stays true when something is logged later ({@link #policy()}).
 *
 * <p>The label strings are stored with every call and are the keys of the model, effort and style settings: never
 * rename one. A new AI feature is a new constant here; the tests of the {@code lifelog} package then ask the rest.
 */
public enum AiFeature {

    // ---- conversation
    CHAT("companion_chat", new Live(), conversation("chat"), "send", "stream", "answer", "answer_replan",
        "memory_read"),
    /** The first words of a conversation about a week or a day: he has not asked anything yet. */
    CHAT_OPENING("companion_chat", new Live(), begun(talk("chat_opening")), "opening_turn"),
    /** Decides what the answer needs before it is written. */
    CHAT_PLAN("companion_chat", new Live(), conversation("chat_plan"), "plan", "plan_replan", "conversation_plan"),
    CHAT_ATTACHMENT("companion_chat", reads("one picture or file he sent"), null, "photo_note", "file_note"),
    CHAT_ATTRIBUTION("companion_chat", reads("a finished answer and the sources it was given"), null,
        "answer_attribution", "council_attribution"),
    CHAT_FOLLOW_UPS("companion_chat", reads("a finished answer, to offer the next question"), null, "follow_ups"),
    CHAT_GEAR("companion_chat", reads("one message: is it about his own data"), null, "gear"),
    CHAT_FAST_PATH("chat_fast_path", reads("one message: does it need the whole chain"), null, "classify"),
    /** The answer written again because a check failed; it gets the answer's own prompt. */
    CHAT_RETRY("companion_advisor", new Live(), conversation("chat_retry"), "retry"),
    CHAT_CHECK("companion_advisor", reads("a finished answer and the facts it was given"), null, "verdict_check"),
    TRANSCRIPTION("companion", reads("one voice message"), null, "transcribe"),

    // ---- the day and its texts
    BRIEF("boop_brief", new Rewrite(1, ON_READ), begun(brief()), "verdicts"),
    /** Written again by its own listener when the night or the evening before it changes. */
    NIGHT_REVIEW("boop_brief", new Rewrite(1, OWN_JOB), night(), "night"),
    DAY_CLOSE_LINE("boop_day_close", new Rewrite(1, ON_READ), sentence("day_close_line")
        .exclude(FactType.DAY_CLOSE, "the prompt tells the close itself"), "day_line"),
    CHECK_IN_LINE("boop_day_close", new Rewrite(1, ON_READ), sentence("check_in_line")
        .exclude(FactType.CHECK_IN, "the prompt tells the day's check-ins itself")
        .exclude(FactType.DAILY_METRIC, "the check-in keeps the watch's numbers of its own hour")
        .withoutStanding("one sentence about how he is at that hour: goals and targets draw it away"), "checkin_line"),
    /** A day gets its words once it is over; the open day shows its numbers only. */
    DAY_REVIEW("day_review", new Rewrite(AiFeature.REWRITE_DAYS, BACKGROUND),
        begun(closed("day_review", 1, Detail.FULL)), "narrate"),
    DAILY_SUMMARY("companion_daily_summary", new Rewrite(AiFeature.REWRITE_DAYS, OWN_JOB),
        remembered("daily_summary", 1, Detail.FULL)
            .withoutStanding("it is a memory of that day: what he aims at now says nothing about it"), "narrative"),
    WEEKLY_SUMMARY("companion_consolidation", new Rewrite(AiFeature.REWRITE_DAYS, OWN_JOB),
        remembered("weekly_summary", 7, Detail.HEADLINE), "weekly"),
    MONTHLY_SUMMARY("companion_consolidation", new Rewrite(AiFeature.REWRITE_DAYS, OWN_JOB),
        remembered("monthly_summary", 31, Detail.HEADLINE), "monthly"),
    WEEKLY_REVIEW("proactive_weekly_review", new Rewrite(AiFeature.REWRITE_DAYS, BACKGROUND),
        listing(closed("weekly_review", 7, Detail.HEADLINE)).learns(), "generate"),
    MEMOIR("proactive_memoir", new Rewrite(AiFeature.REWRITE_DAYS, BACKGROUND),
        listing(closed("memoir", 7, Detail.HEADLINE)).learns(), "generate"),
    WEEKLY_SUGGESTION("proactive_weekly", new Rewrite(AiFeature.REWRITE_DAYS, BACKGROUND),
        begun(listing(closed("weekly_suggestion", 7, Detail.HEADLINE))).learns()
            .withoutStanding("it plans the week that begins: what holds is told as of today, not as of last Sunday"),
        "generate"),
    /** Watches its own foods and amounts only (owner, 2026-12-14); the meal's save starts it. */
    MEAL_VERDICT("meal_coach", new Rewrite(AiFeature.REWRITE_DAYS, OWN_JOB), day("meal_verdict")
        .watchOnly(Set.of(FactType.MEAL), "the verdict of a meal is about that meal")
        .withoutFindings("the verdict of a meal is about that meal"), "verdict"),

    // ---- messages, predictions, offers
    /** One exception lives outside: the morning message is written again when its night turns out wrong (decision #353). */
    MESSAGE("proactive_feed", new Snapshot("a message stays as it was sent"), begun(message()), "morning", "midday",
        "evening", "sleep", "weight", "people", "hydration", "advice", "intervention", "setup"),
    ADVICE("proactive_advice", new Snapshot("an advice stays as it was sent"), begun(talk("advice"))
        .withoutFindings("one signal, one suggestion: with more in front of it the model linked what does not belong"),
        "sustained_stress",
        "sleep_debt", "momentum_at_risk", "recovery_needed", "all_healthy", "logging_gap", "missed_workouts",
        "acute_bad_day", "load_fuel_mismatch", "rapid_weight_loss", "joint_overuse", "ignored_nudge", "late_eating",
        "protocol_lapse", "meal_rhythm_drift", "energy_dip_meal_timing", "persistent_pain", "poor_restedness",
        "craving_streak", "motivation_slump", "missing_sleep_goal", "plan_feasibility", "question_feature_abandonment",
        "question_flat_feedback"),
    PREDICTION("proactive_prediction", new Snapshot("a prediction is measured against what it said"),
        offer("prediction"), "generate"),
    CHALLENGE("proactive_challenge", new Snapshot("what he accepted does not change under him"),
        offer("challenge"), "generate"),
    EXPERIMENT("proactive_experiment", new Snapshot("what he accepted does not change under him"),
        offer("experiment"), "generate"),
    DIAGNOSIS("proactive_diagnosis", new OnDemand(), causes(), "generate"),
    QUARTERLY("companion_quarterly", new Snapshot("a finished quarter is told once"),
        remembered("quarterly", 31, Detail.HEADLINE), "season_candidates"),

    // ---- the experts
    OBSERVATION("character", new Recomputed(), learner("observation", 2).budgetChars(8_000)
        .exclude(FactType.MENTION, "an observation is about him, not about who he named"), "observe"),
    COUNCIL("character", new Recomputed(), learner("council", 14), "crosstalk", "propose", "skeptic", "integrate",
        "integrate-complex"),
    COUNCIL_MONTHLY("character", new Recomputed(), learner("council_monthly", 31), "monthly"),
    COUNCIL_BOOTSTRAP("character", new Recomputed(), learner("council_bootstrap", 31), "bootstrap"),
    CHARACTER_PORTRAIT("character", reads("the claims of one chapter that the council has accepted"), null, "portrait"),
    CHARACTER_REPLY("character", new Live(), talk("character_reply"), "reply", "reply-discussion"),
    EXPERT_EXPERIMENT("character", new Snapshot("what he accepted does not change under him"),
        expert("expert_experiment"), "szakertok-experiment"),
    EXPERT_PREDICTION("character", new Snapshot("a prediction is measured against what it said"),
        expert("expert_prediction"), "szakertok-prediction"),
    TEAM_EDITION("character_edition", reads("the posts already chosen for the evening, to give them a voice"), null,
        "voice"),
    TEAM_CHAT("team_chat", new Snapshot("what an expert said in the chat stays said"), begun(talk("team_chat")), "open",
        "resolve"),
    TEAM_CHAT_REPLY("team_chat", new Live(), talk("team_chat_reply"), "reply"),

    // ---- the engines that learn
    HYPOTHESIS("companion_hypothesis", new Recomputed(), evidence("hypothesis", 28), "propose", "critique", "revise"),
    /** A stored card said as a sentence. */
    HYPOTHESIS_WORDING("companion_hypothesis", reads("one stored hypothesis card"), null, "reword"),
    REFLECTION("companion_reflection", new Recomputed(), learner("reflection", 7), "quick_notice", "reflection"),
    RECHECK("companion_recheck", new Recomputed(), evidence("recheck", 28), "drift"),
    PROFILE("companion_profile", new Recomputed(), learner("profile", 14), "assemble"),
    LIFE_EVENTS("companion_graph", new Recomputed(), ownWords("life_events"), "extract_life_events"),
    PEOPLE("people_extraction", new Recomputed(), ownWords("people"), "enrich_and_candidates"),
    KNOWLEDGE_PORTRAIT("companion_portrait", reads("the facts about him that he confirmed"), null, "generate"),
    TEXT_SIGNAL("companion_reflection", reads("one text he wrote"), null, "signal_journal_entry", "signal_gratitude",
        "signal_chat_day"),
    FACT_EXTRACTION("companion_fact_extract", reads("one turn of a conversation"), null, "extract"),
    PERSON_FACT_EXTRACTION("companion_person_fact_extract", reads("one turn of a conversation"), null, "extract"),
    FACT_RELATION("companion_fact_relation", reads("two sentences, to compare them"), null, "relation"),
    FACT_MERGE("companion_fact_merge", reads("two sentences, to compare them"), null, "judge"),
    MEMORY_LABEL("memory_label", reads("one memory, to sort it"), null, "classify"),
    GRAPH_EDGES("companion_graph", reads("one finding and the ones it may belong to"), null, "structure_edges"),

    // ---- planning helpers
    TRAINING_PLAN("train_meso_plan", new OnDemand(), planner("training_plan", 28), "generate"),
    TRAINING_TECHNIQUE("train_technique", new OnDemand(), planner("training_technique", 14), "refine"),
    TRAINING_REVIEW("meso_review", new Snapshot("a finished training block is judged once"),
        planner("training_review", 28), "generate"),
    HABIT_SUGGESTION("habit_ai_suggest", new OnDemand(), planner("habit_suggestion", 14), "propose"),
    LIFE_GOAL_SUGGESTION("lifegoal_propose", new OnDemand(), planner("life_goal_suggestion", 14), "propose"),
    RECIPE_WORKSHOP("recipe_workshop", new OnDemand(), planner("recipe_workshop", 7), "turn"),
    RECIPE_CARD("recipe_card", new OnDemand(), planner("recipe_card", 7), "preview"),
    RECIPE_NOTES("recipe_breakdown", reads("one recipe and its computed numbers"), null, "prose"),
    SUPPLEMENT_PLACEMENT("stack_placement", new OnDemand(), planner("supplement_placement", 7), "place"),
    MEAL_PLAN_CHECK("slot_template", new OnDemand(), planner("meal_plan_check", 7), "evaluate"),
    EVENT_SCORE("capacity_event_score", reads("one calendar event: how much it takes"), null, "score"),
    PROPOSAL_WORDS("capacity_proposal_words", reads("a ready proposal, to put it in words"), null, "words"),

    // ---- one photo, one text
    MEAL_DRAFT("meal_draft", reads("one meal, from a photo or a sentence"), null, "photo", "text"),
    PANTRY_PHOTO("pantry_photo", reads("one packaging"), null, "extract"),
    PANTRY_QUICK_ADD("pantry_quick_add", reads("the name of one food"), null, "estimate"),
    PANTRY_IMPORT("pantry_scrape", reads("one web page of a food"), null, "extract"),
    RECIPE_IMPORT("recipe_import", reads("one recipe, from a photo or a text"), null, "text", "photo"),
    RECIPE_COOKED("recipe_cooked", reads("one sentence about what he cooked"), null, "match", "extract"),
    SLEEP_SHOT("sleep_shot", reads("one screenshot of a sleep app"), null, "extract"),

    // ---- money and mail: they never see the rest of his life, nor it them; their calls are stored without the text
    MONEY_SMS("penz_sms", reads("one bank message; money stays with money"), null, "parse"),
    MONEY_DIGEST("penz_digest", reads("market news; money stays with money"), null, "narrate"),
    MONEY_PROPOSAL("penz_proposal", reads("one computed proposal; money stays with money"), null, "narrate"),
    MONEY_WEEKLY("penz_weekly", reads("the week of his holdings; money stays with money"), null, "narrate"),
    MAIL_CLASSIFY("mail_classify", reads("one letter; a letter is somebody else's text"), null, "classify"),
    MAIL_SCORE("mail_score", reads("a list of offers; a letter is somebody else's text"), null, "score"),
    MAIL_SCREEN("mail_screen", reads("one letter; a letter is somebody else's text"), null, "screen"),

    // ---- the machine room
    RECALL("companion_recall", reads("one question, to look up memories with"), null, "recall_warm", "recall_embed",
        "recall_embed_background", "query_rewrite", "rerank"),
    MEMORY_EMBEDDING("embed_memory", reads("one memory, to make it searchable"), null, "document", "document_chunk",
        "reembedding_batch", "forget_check", "neighbour_check"),
    MEMORY_HEALTH("memory_health", reads("a fixed sentence that is about nobody"), null, "canary_embed"),
    /** Never a call's own label, only the name its settings go by: the call is billed to the text's writer. */
    SECOND_LOOK("second_look", reads("a finished text and the input it was written from"), null),
    ADMIN_REPLAY("admin_replay", reads("one stored question, asked again to see how the search works"), null,
        "query_rewrite", "rerank", "recall_embed"),
    SMOKE("companion_smoke", reads("a greeting, to see that the provider answers"), null, "hello");

    private static final String CONFIRMED = "he said yes to them, so they stand among the confirmed facts there";
    private static final String LISTED = "the prompt lists them itself, with their numbers";

    /** How long a stored text of a closed period is still written again (owner, 2026-12-29: two weeks). */
    public static final int REWRITE_DAYS = 14;

    private static final Set<String> PAYLOAD_FREE = Set.of(MONEY_SMS.feature, MONEY_DIGEST.feature,
        MONEY_PROPOSAL.feature, MONEY_WEEKLY.feature, MAIL_CLASSIFY.feature, MAIL_SCORE.feature, MAIL_SCREEN.feature);

    private final String feature;
    private final FreshnessPolicy policy;
    private final ContextProfile profile;
    private final Set<String> operations;

    AiFeature(String feature, FreshnessPolicy policy, ContextProfile profile, String... operations) {
        this.feature = feature;
        this.policy = policy;
        this.profile = profile;
        this.operations = Collections.unmodifiableSet(new LinkedHashSet<>(Arrays.asList(operations)));
    }

    /** The stored label; several constants can share one, their operations tell them apart. */
    public String feature() {
        return feature;
    }

    /** The closed set of operations this kind of text is made with. */
    public Set<String> operations() {
        return operations;
    }

    public FreshnessPolicy policy() {
        return policy;
    }

    /** Whether it is about the owner's life; if so, {@link #profile()} says what it sees. */
    public boolean personal() {
        return !(policy instanceof Extraction);
    }

    public Optional<ContextProfile> profile() {
        return Optional.ofNullable(profile);
    }

    /** False when neither the prompt nor the answer may be kept in the call log, only the cost and the sizes. */
    public boolean keepsPayload() {
        return keepsPayload(feature);
    }

    public static boolean keepsPayload(String feature) {
        return !PAYLOAD_FREE.contains(feature);
    }

    /** The constant behind a stored label; empty for a label no code makes any more. */
    public static Optional<AiFeature> of(String feature, String operation) {
        return Arrays.stream(values()).filter(f -> f.feature.equals(feature) && f.operations.contains(operation))
            .findFirst();
    }

    // ---- the shapes of the profiles

    private static FreshnessPolicy reads(String what) {
        return new Extraction("it reads " + what);
    }

    /** Talks with him about now: today and tomorrow's plans in full, the week behind in short. */
    private static ContextProfile talk(String name) {
        return ContextProfile.of(name).window(Window.lastDays(7), Detail.HEADLINE).window(Window.TODAY, Detail.FULL)
            .window(Window.nextDays(1), Detail.FULL);
    }

    /** His words about a person are in the conversation, in its recall or in what Atlas knows of them. */
    private static ContextProfile conversation(String name) {
        return talk(name).withoutWords(FactType.MENTION, "one request would say the same sentence twice")
            .exclude(FindingType.PATTERN, CONFIRMED)
            .exclude(FindingType.CLAIM, "the experts' picture of him has its own block there")
            .exclude(FindingType.MESSAGE, "the messages Atlas sent him have their own block there");
    }

    /** The days before these stand in it already, one line a day; told twice, an old day was told as today's. */
    private static ContextProfile message() {
        return ContextProfile.of("message").window(Window.lastDays(2), Detail.HEADLINE)
            .window(Window.TODAY, Detail.FULL).window(Window.nextDays(1), Detail.FULL)
            .withoutFound("with conclusions in front of it a message held its facts less well (measured on sixty)")
            .exclude(FindingType.PATTERN, CONFIRMED);
    }

    /** A text Atlas begins: people come up only when he brings them up. */
    private static ContextProfile begun(ContextProfile profile) {
        return profile.exclude(FactType.MENTION, "Atlas never brings up a person first");
    }

    /** The day it is about; not the next one, whose logs would make a text about yesterday look old. */
    private static ContextProfile day(String name) {
        return ContextProfile.of(name).window(Window.TODAY, Detail.FULL);
    }

    /** One sentence of Atlas after a close or a check-in: what the phone sends right behind those changes nothing. */
    private static ContextProfile sentence(String name) {
        return begun(day(name)).watchOnly(
            EnumSet.complementOf(EnumSet.of(FactType.DAILY_METRIC, FactType.JOURNAL)),
            "steps move with every sync, and the entry of the same evening arrives after the sentence")
            .withoutFindings("one sentence about that day: an old conclusion would take its place");
    }

    private static ContextProfile brief() {
        return ContextProfile.of("brief").window(Window.lastDays(2), Detail.HEADLINE).window(Window.TODAY, Detail.FULL)
            .window(Window.nextDays(1), Detail.HEADLINE)
            .watchOnly(EnumSet.complementOf(EnumSet.of(FactType.DAILY_METRIC)),
                "steps and pulse move with every sync of the watch")
            .withoutSaid("the page shows them right next to it");
    }

    /** Kept as a memory of the period. */
    private static ContextProfile remembered(String name, int days, Detail detail) {
        return closed(name, days, detail).learns()
            .withoutFindings("a conclusion in a memory would come back as something that happened");
    }

    /** The prompt of these lists the patterns and the predictions itself, with their numbers. */
    private static ContextProfile listing(ContextProfile profile) {
        return profile.exclude(FindingType.PATTERN, LISTED).exclude(FindingType.PREDICTION, LISTED);
    }

    /** The night, the evening before it and the morning it led to. */
    private static ContextProfile night() {
        return ContextProfile.of("night_review").window(Window.lastDays(2), Detail.FULL)
            .watchOnly(EnumSet.of(FactType.SLEEP, FactType.DAYTIME_SLEEP, FactType.MEAL, FactType.INTAKE_MARK, FactType.WATER,
                FactType.SPORT, FactType.GYM, FactType.RUN, FactType.WATCH_WORKOUT, FactType.CHECK_IN, FactType.DAY_MARKER),
                "the words are about the night and what could have touched it")
            .withoutFindings("it weighs this one night, not what other nights were like");
    }

    /** A finished period and nothing outside it, so a late log makes only its own period old. */
    private static ContextProfile closed(String name, int days, Detail detail) {
        return ContextProfile.of(name).window(Window.lastDays(days), detail)
            .watchOnly(EnumSet.complementOf(EnumSet.of(FactType.PLANNED_SESSION, FactType.DAILY_METRIC)),
                "a timetable changed today says nothing new about a day that is over, and the watch corrects the totals "
                    + "of past days for a week by itself")
            .withoutSaid("a closed period is told from what happened in it, not from what was written about it");
    }

    /** What Atlas proposes to him by itself. */
    private static ContextProfile offer(String name) {
        return begun(weeks(name, 2)).exclude(FindingType.PATTERN, LISTED);
    }

    /** An expert builds on the opinions of the team, and the prompt lists those with the ids the answer must name. */
    private static ContextProfile expert(String name) {
        return begun(weeks(name, 2)).exclude(FindingType.CLAIM, LISTED);
    }

    /** What led to it: the days before, and nothing that only comes after them. */
    private static ContextProfile causes() {
        return begun(ContextProfile.of("diagnosis").window(Window.lastDays(14), Detail.HEADLINE)
            .window(Window.TODAY, Detail.FULL)).exclude(FindingType.PATTERN, LISTED)
            .withoutSaid("a cause is looked for in what happened, not in how it was told");
    }

    private static ContextProfile weeks(String name, int weeks) {
        return ContextProfile.of(name).window(Window.lastDays(7 * weeks), Detail.HEADLINE)
            .window(Window.TODAY, Detail.FULL).window(Window.nextDays(7), Detail.HEADLINE)
            .window(Window.nextDays(1), Detail.FULL)
            .withoutSaid("an offer builds on what was found, not on how it was told");
    }

    /** Draws conclusions about him, so a pause of learning hides those days from it. */
    private static ContextProfile learner(String name, int days) {
        return ContextProfile.of(name).window(Window.lastDays(days), Detail.HEADLINE).window(Window.TODAY, Detail.FULL)
            .learns().withoutFindings("a finding is never evidence: what learns reads facts only");
    }

    /** What he wrote that day, for a finder that reads his words only. */
    private static ContextProfile ownWords(String name) {
        return learner(name, 1)
            .exclude(FactType.MENTION, "a person he named stands in the text that is read anyway");
    }

    /** What may be cited one by one: as far back as the record catalogue reads, and only what happened. */
    private static ContextProfile evidence(String name, int days) {
        return learner(name, days)
            .exclude(FactType.PLANNED_SESSION, "a weekly slot proves nothing, its row is not of a day")
            .exclude(FactType.NEEDS, "a life sign is the app's own sum of the other facts, not another one");
    }

    private static ContextProfile planner(String name, int days) {
        return ContextProfile.of(name).window(Window.lastDays(days), Detail.HEADLINE)
            .window(Window.TODAY, Detail.FULL).window(Window.nextDays(7), Detail.HEADLINE)
            .withoutIntimate("a plan needs what he did, not what he wrote in his diary")
            .exclude(FactType.MENTION, "whom he met does not change a plan")
            .withoutSaid("a plan builds on what was found, not on how it was told");
    }
}
