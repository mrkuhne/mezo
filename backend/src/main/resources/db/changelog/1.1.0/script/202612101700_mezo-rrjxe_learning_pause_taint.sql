-- "Most ne tanulj" (mezo-rrjxe): an edit made DURING a pause to a row created BEFORE it must stay out of every
-- learning and recall path, but created_at alone cannot tell. A trigger on each text-bearing table marks the row in
-- learning_pause_taint whenever one of its prose columns changes while the owner's pause is in effect. Marks are
-- never removed (owner decision D1, "vegleg kimarad"). A trigger rather than application code, so no write path
-- (service, import, repair) can forget it.
create table learning_pause_taint (
    source_kind  varchar(40)  not null,
    source_id    uuid         not null,
    created_by   uuid         not null,
    tainted_at   timestamptz  not null default now(),
    constraint pk_learning_pause_taint primary key (source_kind, source_id),
    constraint fk_learning_pause_taint_created_by_app_user_id
        foreign key (created_by) references app_user (id) on delete cascade
);
create index idx_learning_pause_taint_user on learning_pause_taint (created_by);

create function learning_pause_taint_mark() returns trigger language plpgsql as $fn$
declare
    col text;
    changed boolean := false;
begin
    foreach col in array TG_ARGV loop
        if (to_jsonb(NEW) ->> col) is distinct from (to_jsonb(OLD) ->> col) then
            changed := true;
            exit;
        end if;
    end loop;
    if changed and exists (select 1 from learning_pause lp
            where lp.created_by = NEW.created_by and lp.is_deleted = false and now() >= lp.started_at
              and now() < coalesce(lp.ended_at, lp.planned_end_at, 'infinity'::timestamptz)) then
        insert into learning_pause_taint (source_kind, source_id, created_by)
        values (TG_TABLE_NAME, NEW.id, NEW.created_by) on conflict do nothing;
    end if;
    return NEW;
end
$fn$;
create trigger trg_journal_entry_learning_pause_taint after update on journal_entry for each row execute function learning_pause_taint_mark('text');
create trigger trg_gratitude_entry_learning_pause_taint after update on gratitude_entry for each row execute function learning_pause_taint_mark('text');
create trigger trg_decision_entry_learning_pause_taint after update on decision_entry for each row execute function learning_pause_taint_mark('decision_text', 'outcome_text');
create trigger trg_ritual_day_learning_pause_taint after update on ritual_day for each row execute function learning_pause_taint_mark('reflection_text');
create trigger trg_check_in_learning_pause_taint after update on check_in for each row execute function learning_pause_taint_mark('note');
create trigger trg_activity_log_learning_pause_taint after update on activity_log for each row execute function learning_pause_taint_mark('text');
create trigger trg_workout_session_learning_pause_taint after update on workout_session for each row execute function learning_pause_taint_mark('note', 'closing_note');
create trigger trg_exercise_learning_pause_taint after update on exercise for each row execute function learning_pause_taint_mark('note');
create trigger trg_exercise_set_learning_pause_taint after update on exercise_set for each row execute function learning_pause_taint_mark('note');
create trigger trg_sport_session_learning_pause_taint after update on sport_session for each row execute function learning_pause_taint_mark('notes');
create trigger trg_sleep_log_learning_pause_taint after update on sleep_log for each row execute function learning_pause_taint_mark('notes');
create trigger trg_weight_log_learning_pause_taint after update on weight_log for each row execute function learning_pause_taint_mark('note');
create trigger trg_run_session_log_learning_pause_taint after update on run_session_log for each row execute function learning_pause_taint_mark('notes');
create trigger trg_daily_intention_learning_pause_taint after update on daily_intention for each row execute function learning_pause_taint_mark('reflection');
create trigger trg_intention_focus_learning_pause_taint after update on intention_focus for each row execute function learning_pause_taint_mark('text');
