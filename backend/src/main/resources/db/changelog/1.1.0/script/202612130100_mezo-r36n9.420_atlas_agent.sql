-- Atlas Intelligence agent plans (bd mezo-r36n9.420, workstream W5): the step ledger of a multi-step plan card.
-- One row per step of an `agent_plan` chat action: its state, the idempotency key it runs under, what its own
-- undo needs, and why it failed. action_id points at chat_action.id WITHOUT a foreign key on purpose: the card's
-- row is held FOR UPDATE by the confirming transaction while each step commits in its own transaction, and a
-- foreign key insert would wait for that lock and deadlock the confirm.
create table atlas_plan_step (
    id              uuid         not null default gen_random_uuid(),
    created_by      uuid         not null,
    is_deleted      boolean      not null default false,
    created_at      timestamptz  not null default now(),
    action_id       uuid         not null,
    step_index      smallint     not null,
    type            varchar(24)  not null,
    args            jsonb        not null,
    state           varchar(16)  not null default 'pending',
    idempotency_key uuid         not null,
    undo            jsonb,
    error_code      varchar(64),
    executed_at     timestamptz,
    undone_at       timestamptz,
    constraint pk_atlas_plan_step_id primary key (id),
    constraint fk_atlas_plan_step_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint ck_atlas_plan_step_state check (state in ('pending', 'done', 'failed', 'skipped', 'undone', 'undo_refused')),
    constraint ck_atlas_plan_step_index check (step_index >= 1)
);
create unique index uq_atlas_plan_step_action_index on atlas_plan_step (action_id, step_index) where is_deleted = false;
create index idx_atlas_plan_step_owner_action on atlas_plan_step (created_by, action_id) where is_deleted = false;
