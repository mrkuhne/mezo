package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * Guard G1 of the common source (mezo-r36n9.585, spec §6): every table that belongs to the owner is sorted into a
 * class. A new table fails here until someone decides what it is:
 *
 * <ul>
 *   <li>something the owner logs, plans or leaves out on a day: add it to a {@link FactType} (with a reader), and every
 *       AI feature gets it from then on;</li>
 *   <li>something that holds for longer than a day: add it to a {@link StandingType};</li>
 *   <li>anything else: put it in one of the lists below, with the reason.</li>
 * </ul>
 */
class TableRegistryTest extends AbstractIntegrationTest {

    enum Kind {
        /** Something the app worked out from the facts that is not on the shelf ({@link FindingType}); say why. */
        FINDING,
        /** Text the AI wrote that no other feature is told of; it has a freshness rule in {@code AiFeature}. */
        AI_OUTPUT,
        /** The owner's setting or catalogue: a fact that uses it carries its own copy. */
        SETTING,
        /** Bookkeeping of the app itself; no AI feature may treat it as the owner's life. */
        TECHNICAL,
        /** Money and mail: they never reach the common source. */
        PRIVATE
    }

    record Entry(Kind kind, String reason) {}

    private static final TreeMap<String, Entry> OTHERS = new TreeMap<>();

    private static void put(Kind kind, String reason, String... tables) {
        for (String table : tables) {
            if (OTHERS.put(table, new Entry(kind, reason)) != null) {
                throw new IllegalStateException(table + " is listed twice");
            }
        }
    }

    static {
        put(Kind.FINDING, "a step of a calculation: its result is told as a standing fact or a series",
            "capacity_pattern", "expenditure_estimate", "text_signal", "calendar_event_score");
        put(Kind.FINDING, "the answer to one question of his: what it leans on is told as facts and patterns", "diagnosis");
        put(Kind.FINDING, "what the memory learned: the recall and the picture of him tell it in blocks of their own",
            "learned_fact", "knowledge_fact", "knowledge_fact_revision", "knowledge_node", "knowledge_edge", "person_fact",
            "memory_item");
        put(Kind.FINDING, "only the frame of the claims", "character_dimension");
        put(Kind.AI_OUTPUT, "a text the AI wrote from the facts",
            "boop_night_review", "daily_summary", "period_summary", "weekly_suggestion", "memoir", "day_close_line_cache", "knowledge_portrait", "character_portrait_revision",
            "character_conference", "character_council_edition", "character_szakertok_day", "character_reply",
            "team_chat_line", "team_chat_thread", "team_edition", "team_edition_post", "meso_week_proposal",
            "capacity_proposal", "goal_suggestion", "mesocycle_report", "challenge");
        put(Kind.SETTING, "how the owner set the app up; the facts name what was used",
            "companion_preferences", "gym_profile", "habit_chain", "habit_chain_pause", "habit_def",
            "learning_pause", "meal_slot_template", "meso_template", "notification_pref", "notification_schedule",
            "effect_mute", "team_chat_exception", "training_year_plan", "training_year_block", "workout_timing_profile",
            "exercise_weight_gap", "invite");
        put(Kind.SETTING, "a catalogue: a logged meal, dose or set carries its own copy of the values",
            "exercise_catalog", "food_alias", "pantry_catalog", "pantry_import", "pantry_item",
            "pantry_item_definition_archive", "recipe", "recipe_ingredient", "shopping_item", "shopping_list",
            "person", "stored_image");
        put(Kind.TECHNICAL, "the chat itself: what is logged or learned from it is a fact or a finding of its own",
            "ai_conversation", "ai_message", "ai_draft_outcome", "chat_action", "chat_file", "chat_photo_upload",
            "meal_draft_job");
        put(Kind.TECHNICAL, "what the owner thinks of a text or a proposal, not something of their day",
            "message_feedback", "feedback_rollup", "capacity_event_feedback", "team_chat_exception_hit",
            "memory_retrieval_feedback");
        put(Kind.TECHNICAL, "which day changed and when, without the content", "fact_change");
        put(Kind.TECHNICAL, "the signature of the facts a stored text was written from", "ai_output_state");
        put(Kind.TECHNICAL, "points and progress worked out from the facts",
            "activity_log", "coin_event", "credit_account", "credit_ledger", "daily_quest", "gamification_profile",
            "level_up_event", "owned_title", "perk_unlock", "skill_progress", "weekly_score", "muscle_group_volume_log",
            "life_goal_pillar_day", "tutorial_progress");
        put(Kind.TECHNICAL, "machinery of the memory",
            "memory_embedding", "memory_forget_veto", "memory_job", "memory_retrieval_result", "memory_retrieval_run",
            "memory_synthesis_state", "memory_vector", "fact_merge_ledger", "learning_pause_taint",
            "proactive_memory_use");
        put(Kind.TECHNICAL, "machinery of the server and the phone",
            "apns_device", "app_notification", "push_log", "push_subscription", "llm_log_history", "feature_usage",
            "screen_event", "companion_flag_trace", "companion_message_attempt",
            "capacity_live_state", "character_council_quota", "character_maturity_week", "character_run");
        put(Kind.TECHNICAL, "raw samples behind the daily watch numbers", "health_sample");
        put(Kind.PRIVATE, "money", "penz_account", "penz_api_key", "penz_category", "penz_digest", "penz_holding",
            "penz_holding_event", "penz_invest_txn", "penz_month_close", "penz_paper_trade", "penz_product",
            "penz_proposal", "penz_recurring_rule", "penz_savings_goal", "penz_settings", "penz_sms_message",
            "penz_transaction", "penz_weekly_review");
        put(Kind.PRIVATE, "mail", "mail_feedback", "mail_folder_cursor", "mail_item", "mail_mailbox", "mail_message",
            "mail_run", "mail_sender_rule");
    }

    @Autowired private JdbcTemplate jdbc;

    @Test
    void everyOwnedTableIsClassified() {
        TreeSet<String> owned = new TreeSet<>(jdbc.queryForList("""
            select distinct c.table_name from information_schema.columns c
              join information_schema.tables t on t.table_schema = c.table_schema and t.table_name = c.table_name
             where c.table_schema = 'public' and c.column_name in ('created_by', 'user_id')
               and t.table_type = 'BASE TABLE'
            """, String.class));
        owned.removeIf(t -> t.startsWith("b1_backup_")); // a one-time safety copy of an old migration

        TreeSet<String> unsorted = new TreeSet<>(owned);
        unsorted.removeAll(classified());
        assertThat(unsorted).as("a new table of the owner: sort it into a FactType, a StandingType, a FindingType or a list here")
            .isEmpty();

        TreeSet<String> stale = new TreeSet<>(classified());
        stale.removeAll(owned);
        assertThat(stale).as("listed, but no such table with an owner").isEmpty();
    }

    @Test
    void aTableHasOneClass() {
        List<String> all = java.util.stream.Stream.of(facts(), standing(), findings(), OTHERS.keySet()).flatMap(Set::stream).toList();
        assertThat(all).doesNotHaveDuplicates();
    }

    private static Set<String> classified() {
        return java.util.stream.Stream.of(facts(), standing(), findings(), OTHERS.keySet()).flatMap(Set::stream)
            .collect(Collectors.toCollection(TreeSet::new));
    }

    private static Set<String> facts() {
        return Arrays.stream(FactType.values()).flatMap(t -> t.tables().stream()).collect(Collectors.toSet());
    }

    private static Set<String> findings() {
        return Arrays.stream(FindingType.values()).flatMap(t -> t.tables().stream()).collect(Collectors.toSet());
    }

    private static Set<String> standing() {
        return Arrays.stream(StandingType.values()).flatMap(t -> t.tables().stream()).collect(Collectors.toSet());
    }
}
