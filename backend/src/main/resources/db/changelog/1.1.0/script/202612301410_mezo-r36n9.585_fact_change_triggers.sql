-- Every table with something the owner logs, plans or leaves out, and every longer-lived state (mezo-r36n9.585). The list
-- follows FactType and StandingType; FactChangeSignalIT fails for a table of theirs that is missing here. Text and
-- numbers the app writes on a record (the meal coach's verdict, the day-close line) are not the owner's data.
do $do$
begin
    perform fact_change_attach('meal', 'MEAL', 'select r.meal_date, r.meal_date', 'breakdown,score');
    perform fact_change_attach('meal_item', 'MEAL', 'select p.meal_date, p.meal_date from meal p where p.id = r.meal_id');
    perform fact_change_attach('intake_day_mark', 'INTAKE_MARK', 'select r.day, r.day');
    perform fact_change_attach('water_log', 'WATER', 'select r.log_date, r.log_date');
    perform fact_change_attach('supplement_intake', 'SUPPLEMENT', 'select r.taken_date, r.taken_date');
    perform fact_change_attach('medication_dose', 'MEDICATION', 'select r.administered_date, r.administered_date');
    perform fact_change_attach('weight_log', 'WEIGHT', 'select r.date, r.date');
    perform fact_change_attach('sleep_log', 'SLEEP', 'select r.date, r.date');
    perform fact_change_attach('check_in', 'CHECK_IN', 'select r.date, r.date');
    perform fact_change_attach('check_in_snapshot', 'CHECK_IN', 'select p.date, p.date from check_in p where p.id = r.check_in_id');
    perform fact_change_attach('sport_session', 'SPORT', 'select r.date, r.date');
    perform fact_change_attach('workout_session', 'GYM', 'select r.date, r.date where r.date is not null');
    perform fact_change_attach('exercise', 'GYM', 'select p.date, p.date from workout_session p where p.id = r.workout_session_id and p.date is not null');
    perform fact_change_attach('exercise_set', 'GYM', 'select p.date, p.date from workout_session p where p.date is not null and p.id = coalesce(r.workout_session_id, (select e.workout_session_id from exercise e where e.id = r.exercise_id))');
    perform fact_change_attach('exercise_feedback', 'GYM', 'select p.date, p.date from workout_session p where p.id = r.workout_session_id and p.date is not null');
    perform fact_change_attach('exercise_discomfort', 'GYM', 'select r.noted_on, r.noted_on');
    perform fact_change_attach('run_session_log', 'RUN', 'select r.date, r.date');
    perform fact_change_attach('wearable_workout', 'WATCH_WORKOUT', 'select r.date, r.date');
    perform fact_change_attach('daily_metric', 'DAILY_METRIC', 'select r.date, r.date');
    perform fact_change_attach('calendar_event', 'CALENDAR_EVENT', 'select r.date, r.date');
    perform fact_change_attach('sport_event', 'SPORT_EVENT', 'select r.date, r.date');
    perform fact_change_attach('gym_schedule_slot', 'PLANNED_SESSION', 'select null::date, null::date');
    perform fact_change_attach('sport_schedule_slot', 'PLANNED_SESSION', 'select null::date, null::date');
    perform fact_change_attach('workout_time_override', 'PLANNED_SESSION', 'select r.date, r.date');
    perform fact_change_attach('planned_skip', 'SKIP', 'select r.date, r.date');
    perform fact_change_attach('sport_slot_skip', 'SKIP', 'select r.date, r.date');
    perform fact_change_attach('recovery_period', 'RECOVERY', 'select r.start_date, r.ended_on');
    perform fact_change_attach('recovery_day_release', 'RECOVERY', 'select r.date, r.date');
    perform fact_change_attach('journal_entry', 'JOURNAL', 'select r.occurred_on, r.occurred_on');
    perform fact_change_attach('gratitude_entry', 'GRATITUDE', 'select r.occurred_on, r.occurred_on');
    perform fact_change_attach('decision_entry', 'DECISION', 'select d.day, d.day from unnest(array[r.decided_on, owner_day(r.reviewed_at)]) d(day) where d.day is not null');
    perform fact_change_attach('intention_focus', 'INTENTION', 'select r.focus_date, r.focus_date');
    perform fact_change_attach('daily_intention', 'INTENTION', 'select r.intention_date, r.intention_date');
    perform fact_change_attach('habit_day', 'HABIT', 'select r.habit_date, r.habit_date');
    perform fact_change_attach('ritual_day', 'RITUAL', 'select r.ritual_date, r.ritual_date');
    perform fact_change_attach('day_close', 'DAY_CLOSE', 'select r.close_date, r.close_date', 'boop_line,boop_line_hash');
    perform fact_change_attach('day_marker', 'DAY_MARKER', 'select r.marker_date, r.marker_date');
    perform fact_change_attach('needs_day', 'NEEDS', 'select r.needs_date, r.needs_date');
    perform fact_change_attach('mention', 'MENTION', 'select owner_day(r.ts), owner_day(r.ts)', 'tone');
    perform fact_change_attach('experiment_day', 'EXPERIMENT_DAY', 'select r.day, r.day');
    perform fact_change_attach('day_adjustment', 'DAY_ADJUSTMENT', 'select r.date, r.date');
    perform fact_change_attach('workout_day_adjustment', 'DAY_ADJUSTMENT', 'select r.date, r.date');
    perform fact_change_attach('readiness_choice', 'DAY_ADJUSTMENT', 'select r.date, r.date');

    -- what holds for longer than a day
    perform fact_change_attach('biometric_profile', 'standing.PROFILE', 'select null::date, null::date');
    perform fact_change_attach('sensitivity_profile', 'standing.PROFILE', 'select null::date, null::date');
    perform fact_change_attach('goal', 'standing.GOAL', 'select null::date, null::date');
    perform fact_change_attach('goal_plan_link', 'standing.GOAL', 'select null::date, null::date');
    perform fact_change_attach('fuel_settings', 'standing.TARGETS', 'select null::date, null::date');
    perform fact_change_attach('diet_settings', 'standing.TARGETS', 'select null::date, null::date');
    perform fact_change_attach('kaja_goal_override', 'standing.TARGETS', 'select null::date, null::date');
    perform fact_change_attach('season', 'standing.SEASON', 'select null::date, null::date');
    perform fact_change_attach('season_revision', 'standing.SEASON', 'select null::date, null::date');
    perform fact_change_attach('season_allowed_recipe', 'standing.SEASON', 'select null::date, null::date');
    perform fact_change_attach('season_staple', 'standing.SEASON', 'select null::date, null::date');
    perform fact_change_attach('season_experiment', 'standing.SEASON', 'select null::date, null::date');
    perform fact_change_attach('season_menu_week', 'standing.SEASON', 'select null::date, null::date');
    perform fact_change_attach('season_menu_meal', 'standing.SEASON', 'select null::date, null::date');
    perform fact_change_attach('mesocycle', 'standing.MESOCYCLE', 'select null::date, null::date');
    perform fact_change_attach('workout_session', 'standing.MESOCYCLE', 'select null::date, null::date where r.date is null');
    perform fact_change_attach('exercise', 'standing.MESOCYCLE', 'select null::date, null::date from workout_session p where p.id = r.workout_session_id and p.date is null');
    perform fact_change_attach('running_block', 'standing.RUNNING_BLOCK', 'select null::date, null::date');
    perform fact_change_attach('protocol', 'standing.PROTOCOL', 'select null::date, null::date');
    perform fact_change_attach('protocol_item', 'standing.PROTOCOL', 'select null::date, null::date');
    perform fact_change_attach('medication', 'standing.MEDICATION', 'select null::date, null::date');
    perform fact_change_attach('sleep_goal', 'standing.SLEEP_GOAL', 'select null::date, null::date');
    perform fact_change_attach('intention_creed', 'standing.CREED', 'select null::date, null::date');
    perform fact_change_attach('life_goal', 'standing.LIFE_GOALS', 'select null::date, null::date');
    perform fact_change_attach('life_goal_pillar', 'standing.LIFE_GOALS', 'select null::date, null::date');
end
$do$;
