-- Atlas Intelligence core (bd mezo-r36n9.420, workstream W0): the semantic event log the client polls and the
-- per-owner preference store (dashboard personalisation switch, data-use consent per domain).

create table atlas_event (
    id           uuid         not null default gen_random_uuid(),
    created_by   uuid         not null,
    is_deleted   boolean      not null default false,
    created_at   timestamptz  not null default now(),
    type         varchar(40)  not null,
    object_kind  varchar(40),
    object_id    uuid,
    occurred_at  timestamptz  not null,
    payload      jsonb,
    dedupe_key   varchar(160) not null,
    seen_at      timestamptz,
    constraint pk_atlas_event_id primary key (id),
    constraint fk_atlas_event_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade
);
create unique index uq_atlas_event_user_dedupe on atlas_event (created_by, dedupe_key) where is_deleted = false;
create index idx_atlas_event_user_occurred on atlas_event (created_by, occurred_at desc);

create table atlas_preference (
    id          uuid        not null default gen_random_uuid(),
    created_by  uuid        not null,
    is_deleted  boolean     not null default false,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now(),
    pref_key    varchar(60) not null,
    value       jsonb       not null,
    constraint pk_atlas_preference_id primary key (id),
    constraint fk_atlas_preference_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade
);
create unique index uq_atlas_preference_user_key on atlas_preference (created_by, pref_key) where is_deleted = false;
