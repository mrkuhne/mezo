package io.mrkuhne.mezo.support;

import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;
import org.springframework.transaction.annotation.Transactional;

/**
 * Wipes every test-created row between tests while preserving master data
 * (the demodata-seeded owner) — see
 * docs/references/integration_test_framework.md.
 *
 * <p>Runs from {@link AbstractIntegrationTest}'s {@code @BeforeEach}, so every test
 * starts from a known-clean state regardless of what earlier test classes committed
 * to the fixed {@code mezo_test} database.
 *
 * <p><b>Growth rule:</b> every new owned domain table (Slice B+) MUST be added to the
 * TRUNCATE list here in the same change that creates it.
 *
 * <p><b>exercise_catalog and pantry_catalog are hybrid tables</b> (since mezo-52zg / mezo-qw37.4):
 * master rows (created_by null) are loader-owned and must NOT join the TRUNCATE list; only the
 * user-authored rows (created_by set) are deleted here so the startup loaders' content survives.
 */
@TestComponent
@RequiredArgsConstructor
public class ResetDatabase {

    /** JPA-managed shared EntityManager — the one allowed exception to constructor injection. */
    @PersistenceContext
    private EntityManager entityManager;

    private final OwnerProperties ownerProperties;

    private final org.springframework.transaction.PlatformTransactionManager transactionManager;
    private final org.springframework.jdbc.core.JdbcTemplate jdbc;

    @Transactional
    public void resetExceptMasterData() {
        // The TRUNCATEs commit on their own connection (REQUIRES_NEW), never inside a test's outer
        // rollback transaction: TRUNCATE holds an ACCESS EXCLUSIVE lock until its transaction ends,
        // so code that reads or writes on an independent connection (quota reservations; the
        // capacity context lines, which suspend the caller's transaction — mezo-r36n9.17) would wait
        // on the test's own lock forever.
        var truncate = new org.springframework.transaction.support.TransactionTemplate(transactionManager);
        truncate.setPropagationBehavior(org.springframework.transaction.TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        truncate.executeWithoutResult(status -> jdbc.execute("TRUNCATE TABLE character_council_quota CASCADE"));
        // TRUNCATE CASCADE handles FK dependencies between owned domain tables.
        truncate.executeWithoutResult(status -> jdbc.execute(
            "TRUNCATE TABLE atlas_experiment_day, atlas_experiment, atlas_review_storyboard, atlas_interaction, atlas_message_view, atlas_event, atlas_preference, atlas_plan_step, experiment_day, knowledge_portrait, learning_pause_taint, learning_pause, companion_preferences, invite, llm_log_history, screen_event, day_close_line_cache, day_close, check_in_snapshot, daily_metric, wearable_workout, health_sample, apns_device, boop_brief, workout_time_override, calendar_event, gamification_profile, push_subscription, notification_pref, push_log, notification_schedule, app_notification, coin_event, owned_title, needs_day, ritual_day, intention_creed, intention_focus, daily_intention, habit_day, habit_chain_pause, habit_def, habit_chain, activity_log, daily_quest, challenge, diagnosis, experiment, prediction, weekly_review, weekly_score, day_review, memoir, weekly_suggestion, companion_message, text_signal, pattern_event, pattern, daily_summary, period_summary, memory_retrieval_feedback, memory_retrieval_result, memory_retrieval_run, memory_vector, memory_item, memory_embedding, message_feedback, feedback_rollup, ai_draft_outcome, companion_flag_log, companion_flag_trace, knowledge_node, knowledge_edge, fact_merge_ledger, learned_fact, knowledge_fact, chat_action, ai_message, ai_conversation, supplement_intake, protocol_item, protocol, water_log, medication_dose, medication, meal_item, meal, recipe_ingredient, recipe, stored_image, pantry_import, pantry_item, weight_log, sleep_log, sleep_goal, fuel_settings, day_marker, kaja_goal_override, food_alias, meal_draft_job, diet_settings, sensitivity_profile, gym_profile, exercise_discomfort, tutorial_progress, "
                + "meal_slot_template, check_in, journal_entry, decision_entry, gratitude_entry, "
                + "exercise_feedback, exercise_set_leg, exercise_set, exercise, workout_session, muscle_group_volume_log, workout_day_adjustment, readiness_choice, workout_timing_profile, exercise_weight_gap, meso_week_proposal, training_year_block, training_year_plan, mesocycle, "
                + "meso_template, mesocycle_report, "
                + "gym_schedule_slot, sport_schedule_slot, sport_slot_skip, planned_skip, recovery_day_release, recovery_period, sport_event, sport_session, run_session_log, running_block, "
                + "skill_progress, level_up_event, perk_unlock, "
                + "life_goal_pillar_day, life_goal_pillar, life_goal, "
                + "capacity_live_state, capacity_pattern, capacity_proposal, day_adjustment, capacity_event_feedback, calendar_event_score, shopping_item, shopping_list, season_experiment, season_menu_meal, season_menu_week, season_staple, season_revision, season_allowed_recipe, season, intake_day_mark, expenditure_estimate, goal_suggestion, goal_plan_link, goal, biometric_profile, "
                + "character_szakertok_day, team_chat_exception_hit, team_chat_exception, team_chat_line, team_chat_thread, team_edition_post, team_edition, character_council_edition, character_maturity_week, character_claim_revision, character_run, character_portrait_revision, character_conference, character_observation, character_reply, character_claim, character_dimension, "
                + "mail_feedback, mail_item, mail_message, mail_run, mail_folder_cursor, mail_sender_rule, mail_mailbox, "
                + "penz_paper_trade, penz_proposal, penz_product, penz_weekly_review, penz_digest, penz_holding_event, penz_invest_txn, penz_holding, penz_news_article, penz_quote, penz_provider_status, "
                + "penz_savings_goal, penz_transaction, penz_month_close, penz_recurring_rule, penz_category, penz_account, penz_settings, penz_sms_message, penz_api_key, penz_fx_rate, "
                + "proactive_memory_use, effect_link, effect_mute, memory_forget_veto, person_fact, mention, person CASCADE"));
        // Atlas vision (mezo-r36n9.420, W6): the import proposals.
        truncate.executeWithoutResult(status -> jdbc.execute("TRUNCATE TABLE atlas_import_proposal CASCADE"));
        // Hybrid catalog (S4, mezo-qw37.4): user-authored definitions go, loader master rows
        // (created_by IS NULL) survive. MUST run before the app_user delete — the FK is ON DELETE
        // SET NULL, so a deleted test user's rows would otherwise be promoted to master and leak.
        entityManager.createNativeQuery("DELETE FROM pantry_catalog WHERE created_by IS NOT NULL").executeUpdate();
        // Master data (demodata owner) survives; everything else goes. Case-insensitive: AuthService
        // normalises every login/register email to lowercase, so this must match the same way (see
        // mezo-qw37.1 review finding 4 — a mixed-case configured owner email must still be preserved).
        entityManager.createNativeQuery("DELETE FROM app_user WHERE lower(email) <> lower(:ownerEmail)")
            .setParameter("ownerEmail", ownerProperties.ownerEmail())
            .executeUpdate();
        // The surviving owner may have been switched to English by a language test (mezo-n4wf5.11).
        entityManager.createNativeQuery("UPDATE app_user SET language = 'hu' WHERE language <> 'hu'").executeUpdate();
        // User-authored catalog rows go; master content (created_by null) survives for the loader.
        entityManager.createNativeQuery("DELETE FROM exercise_catalog WHERE created_by IS NOT NULL").executeUpdate();
    }
}
