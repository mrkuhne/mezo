-- Background AI meal drafts (bd mezo-r36n9.303, plan docs/superpowers/plans/2026-12-08-boop-etel-ai-naplozas.md Task 7).
-- The phone submits a capture and gets a job id at once; a worker runs the draft and stores the answer.
-- client_ref makes a retried submit (lost 202) land on the same job. The photo bytes live here only until the
-- worker has read them. A worker claims a job atomically (pending → running) so two pods never run it twice; rows older than 7 days are purged by MealDraftJobRetentionJob.

create table meal_draft_job (
    id            uuid        not null default gen_random_uuid(),
    created_by    uuid        not null,
    is_deleted    boolean     not null default false,
    created_at    timestamptz not null default now(),
    client_ref    uuid        not null,
    status        text        not null default 'pending',
    meal_date     date        not null,
    input_text    text        null,
    photo_bytes   bytea       null,
    photo_mime    text        null,
    draft         jsonb       null,
    error_code    text        null,
    started_at    timestamptz null,
    finished_at   timestamptz null,
    constraint pk_meal_draft_job_id primary key (id),
    constraint fk_meal_draft_job_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint ck_meal_draft_job_status check (status in ('pending', 'running', 'ready', 'failed', 'consumed'))
);
create unique index uq_meal_draft_job_owner_client_ref on meal_draft_job (created_by, client_ref);
create index idx_meal_draft_job_owner_status on meal_draft_job (created_by, status) where is_deleted = false;
