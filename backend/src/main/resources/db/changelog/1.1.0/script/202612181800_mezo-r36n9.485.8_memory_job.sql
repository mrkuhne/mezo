-- mezo-r36n9.485.8 (Atlas 2.4, switch durable-jobs): the post-turn memory work as durable rows. A job is written in
-- the SAME transaction as the chat turn (or the forget) it belongs to, so a committed turn always has its jobs; the
-- after-commit listener claims and runs it at once, and a scheduled sweep retries whatever a restart or a failure
-- left behind (backoff 1, 5, 30, 120 minutes; abandoned after 5 attempts). Never any user text here: the turn is
-- re-read by id when the job runs (privacy and forget-safety); payload carries only dates (a forget's days).
-- source_id: the user message (FACT_EXTRACTION, PERSON_FACT_EXTRACTION) or a random id per forget
-- (FORGET_PROPAGATION); ref_id: the turn's assistant message. Done rows are hard-deleted after 14 days.
-- created_at is clock_timestamp(): now() would be the start of a long chat turn's transaction, and the job would look
-- overdue for the recovery sweep the moment it commits.
create table memory_job (
    id              uuid         not null default gen_random_uuid(),
    created_by      uuid         not null,
    kind            varchar(32)  not null,
    source_id       uuid         not null,
    ref_id          uuid,
    payload         jsonb,
    status          varchar(16)  not null default 'pending',
    attempts        integer      not null default 0,
    next_attempt_at timestamptz,
    last_error      varchar(300),
    created_at      timestamptz  not null default clock_timestamp(),
    updated_at      timestamptz  not null default now(),
    constraint pk_memory_job_id primary key (id),
    constraint fk_memory_job_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint uq_memory_job_kind_source unique (kind, source_id),
    constraint ck_memory_job_kind check (kind in ('FACT_EXTRACTION', 'PERSON_FACT_EXTRACTION', 'FORGET_PROPAGATION')),
    constraint ck_memory_job_status check (status in ('pending', 'running', 'done', 'failed', 'abandoned')),
    constraint ck_memory_job_attempts check (attempts >= 0)
);
-- the sweep's scan: everything not finished, oldest first
create index idx_memory_job_open on memory_job (status, created_at) where status in ('pending', 'running', 'failed');
create index idx_memory_job_created_by on memory_job (created_by);
