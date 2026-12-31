-- A–B weeks (mezo-r36n9.593, spec 2026-12-30-atlas-ab-hetek-design.md §6): a block may alternate two weekly plans.
-- One template row per day and week; days with the same key hold the same workout. NULL in both = a one-week block, so
-- nothing is migrated.
alter table workout_session
    add column week_variant varchar(1),
    add column workout_key  uuid,
    add constraint ck_workout_session_week_variant check (week_variant in ('A', 'B'));
comment on column workout_session.week_variant is
    'Template rows of an A–B block: the week this day belongs to. NULL = every week.';
comment on column workout_session.workout_key is
    'Template rows of an A–B block: days with the same key hold the same workout. NULL = stands alone.';

-- An A–B block is 5, 7 or 9 weeks long, and its length is written onto the year block it fills.
alter table training_year_block
    drop constraint ck_training_year_block_weeks,
    add constraint ck_training_year_block_weeks check (weeks between 1 and 9);
