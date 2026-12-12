-- Atlas typed answers (bd mezo-r36n9.420, W1): the view (blocks) a chat answer carries, one row per answer.
create table atlas_message_view (
    id              uuid        not null default gen_random_uuid(),
    created_by      uuid        not null,
    is_deleted      boolean     not null default false,
    created_at      timestamptz not null default now(),
    conversation_id uuid        not null,
    message_id      uuid        not null,
    schema_version  integer     not null,
    payload         jsonb       not null,
    constraint pk_atlas_message_view_id primary key (id),
    constraint fk_atlas_message_view_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint fk_atlas_message_view_message_id_ai_message_id foreign key (message_id) references ai_message (id) on delete cascade
);
create unique index uq_atlas_message_view_message on atlas_message_view (message_id) where is_deleted = false;
create index idx_atlas_message_view_conversation on atlas_message_view (created_by, conversation_id);
