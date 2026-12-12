-- Boop chat action cards (mezo-r36n9.407): what Boop proposed under an answer. The AI only writes the proposal;
-- the owner's tap executes it once (row lock), `undo` holds what the 24 h undo needs. A table of its own because
-- ai_message.tool_outcomes is scrubbed after 90 days.
create table chat_action (
    id              uuid          not null default gen_random_uuid(),
    created_by      uuid          not null,
    is_deleted      boolean       not null default false,
    created_at      timestamptz   not null default now(),
    updated_at      timestamptz   not null default now(),
    conversation_id uuid          not null,
    message_id      uuid          not null,
    position        smallint      not null default 0,
    type            varchar(24)   not null,
    payload         jsonb         not null,
    status          varchar(12)   not null default 'pending',
    reason          varchar(64),
    expires_at      timestamptz   not null,
    executed_at     timestamptz,
    undo            jsonb,
    constraint pk_chat_action_id primary key (id),
    constraint fk_chat_action_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint fk_chat_action_conversation_id foreign key (conversation_id) references ai_conversation (id) on delete cascade,
    constraint fk_chat_action_message_id foreign key (message_id) references ai_message (id) on delete cascade,
    constraint ck_chat_action_status check (status in ('pending', 'done', 'undone', 'dismissed', 'superseded', 'expired'))
);
create index idx_chat_action_message on chat_action (message_id) where is_deleted = false;
create index idx_chat_action_conversation on chat_action (conversation_id, created_at) where is_deleted = false;
