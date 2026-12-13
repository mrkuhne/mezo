-- Atlas Intelligence W4 (bd mezo-r36n9.420): the personal-experiment life cycle (hypothesis, protocol, metrics,
-- baseline, daily adherence observations, decision). Own tables on purpose: the legacy `experiment` rows are closed by
-- ExperimentOutcomeService and counted by the proactive propose cap, so an Atlas experiment stored there would be
-- evaluated and capped by code that does not know it. Season, council and proactive experiments are only READ.

create table atlas_experiment (
    id                 uuid         not null default gen_random_uuid(),
    created_by         uuid         not null,
    is_deleted         boolean      not null default false,
    created_at         timestamptz  not null default now(),
    updated_at         timestamptz  not null default now(),
    title              varchar(120) not null,
    hypothesis         varchar(400) not null,
    goal               varchar(300),
    protocol           varchar(600) not null,
    metrics            jsonb        not null,
    expected_direction varchar(4)   not null,
    status             varchar(12)  not null,
    start_date         date         not null,
    planned_days       integer      not null,
    extended_days      integer      not null default 0,
    baseline_days      integer      not null,
    source_pattern_id  uuid,
    overlap_acknowledged boolean    not null default false,
    safety             jsonb,
    aborted_on         date,
    abort_reason       varchar(300),
    decision           varchar(8),
    decision_note      varchar(400),
    decided_at         timestamptz,
    follow_up          varchar(400),
    constraint pk_atlas_experiment_id primary key (id),
    constraint fk_atlas_experiment_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint ck_atlas_experiment_status check (status in ('running', 'completed', 'aborted')),
    constraint ck_atlas_experiment_expected_direction check (expected_direction in ('up', 'down')),
    constraint ck_atlas_experiment_decision check (decision is null or decision in ('keep', 'drop', 'extend', 'repeat')),
    constraint ck_atlas_experiment_planned_days check (planned_days between 1 and 90),
    constraint ck_atlas_experiment_baseline_days check (baseline_days between 1 and 90)
);
create index idx_atlas_experiment_user_start on atlas_experiment (created_by, start_date desc) where is_deleted = false;
create index idx_atlas_experiment_source_pattern on atlas_experiment (created_by, source_pattern_id) where is_deleted = false;

create table atlas_experiment_day (
    id            uuid         not null default gen_random_uuid(),
    created_by    uuid         not null,
    is_deleted    boolean      not null default false,
    created_at    timestamptz  not null default now(),
    updated_at    timestamptz  not null default now(),
    experiment_id uuid         not null,
    day           date         not null,
    followed      boolean      not null,
    note          varchar(300),
    constraint pk_atlas_experiment_day_id primary key (id),
    constraint fk_atlas_experiment_day_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint fk_atlas_experiment_day_experiment_id_atlas_experiment_id foreign key (experiment_id) references atlas_experiment (id) on delete cascade
);
create unique index uq_atlas_experiment_day_experiment_day on atlas_experiment_day (experiment_id, day) where is_deleted = false;
