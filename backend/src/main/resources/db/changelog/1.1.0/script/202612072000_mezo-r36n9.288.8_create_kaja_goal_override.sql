-- Kaja-célok saját értéke (bd mezo-r36n9.288.8, spec docs/superpowers/specs/2026-12-07-boop-kaja-design.md §5).
-- The owner's own value for one Kaja goal (kcal, protein, fiber, salt, …). One row per user + key; "vissza az
-- automatikusra" deletes the row, so the live automatic target shows again. Kaja targets only — the goal engine,
-- the season and the training-day logic never read this table.

create table kaja_goal_override (
    id          uuid          not null default gen_random_uuid(),
    created_by  uuid          not null,
    is_deleted  boolean       not null default false,
    created_at  timestamptz   not null default now(),
    updated_at  timestamptz   not null default now(),
    goal_key    varchar(24)   not null,
    value       numeric(10,2) not null,
    constraint pk_kaja_goal_override_id primary key (id),
    constraint fk_kaja_goal_override_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint ck_kaja_goal_override_value check (value >= 0),
    constraint uq_kaja_goal_override_user_key unique (created_by, goal_key)
);
