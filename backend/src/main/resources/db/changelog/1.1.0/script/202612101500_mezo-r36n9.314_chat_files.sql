-- Boop chat 1c — file sending (mezo-r36n9.314) + chat photo tagging (mezo-r36n9.329). Additive;
-- rollback = drop both tables and the column.

-- One file sent in a chat question. Like stored_image there is no soft delete: deleting the
-- conversation releases the bytes. read_mode is decided once at upload (FILE = the PDF itself rides
-- the model call, TEXT = the extracted text does).
create table chat_file (
    id uuid primary key,
    created_by uuid not null references app_user(id) on delete cascade,
    conversation_id uuid not null,
    name text not null,
    mime_type text not null,
    size_bytes integer not null,
    page_count integer,
    read_mode varchar(4) not null,
    extracted_text text,
    unread_note text,
    model_bytes bytea,
    file_note text,
    bytes bytea not null,
    created_at timestamp with time zone not null default now(),
    constraint ck_chat_file_read_mode check (read_mode in ('FILE', 'TEXT'))
);
create index ix_chat_file_owner_conversation on chat_file (created_by, conversation_id, created_at);

-- the chat_file sent with a user question; null when none
alter table ai_message add column file_id uuid;

-- stored_image ids uploaded through the chat: only these may ride a question and only these are
-- deleted with a conversation (a meal or recipe photo never is)
create table chat_photo_upload (
    image_id uuid primary key,
    created_by uuid not null references app_user(id) on delete cascade
);
