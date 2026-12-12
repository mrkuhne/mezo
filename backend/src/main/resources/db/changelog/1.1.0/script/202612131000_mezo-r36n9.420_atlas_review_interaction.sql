-- Atlas Intelligence W7 (bd mezo-r36n9.420): the stored storyboards of completed review periods and the short-lived
-- interaction contexts (a tap on an insight, a chart or a workout that opens a conversation).

create table atlas_review_storyboard (
    id               uuid         not null default gen_random_uuid(),
    created_by       uuid         not null,
    is_deleted       boolean      not null default false,
    created_at       timestamptz  not null default now(),
    kind             varchar(10)  not null,
    period_from      date         not null,
    period_to        date         not null,
    input_hash       varchar(64)  not null,
    narrative_source varchar(10)  not null,
    payload          jsonb        not null,
    constraint pk_atlas_review_storyboard_id primary key (id),
    constraint fk_atlas_review_storyboard_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint ck_atlas_review_storyboard_kind check (kind in ('week', 'month', 'year', 'custom')),
    constraint ck_atlas_review_storyboard_narrative_source check (narrative_source in ('computed', 'model')),
    constraint ck_atlas_review_storyboard_period check (period_to >= period_from)
);
create unique index uq_atlas_review_storyboard_user_period on atlas_review_storyboard (created_by, kind, period_from, period_to) where is_deleted = false;

create table atlas_interaction (
    id           uuid         not null default gen_random_uuid(),
    created_by   uuid         not null,
    is_deleted   boolean      not null default false,
    created_at   timestamptz  not null default now(),
    origin       jsonb        not null,
    intent       varchar(20)  not null,
    destination  jsonb        not null,
    opener       jsonb        not null,
    context_refs jsonb        not null,
    expires_at   timestamptz  not null,
    constraint pk_atlas_interaction_id primary key (id),
    constraint fk_atlas_interaction_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade
);
create index idx_atlas_interaction_user_expires on atlas_interaction (created_by, expires_at);
