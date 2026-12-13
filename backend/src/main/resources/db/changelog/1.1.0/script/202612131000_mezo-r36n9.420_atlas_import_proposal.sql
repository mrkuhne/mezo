-- Atlas Intelligence vision (bd mezo-r36n9.420, workstream W6): a persisted, reviewable import proposal.
-- The uploaded file's bytes are never stored: only the hash and the extracted fields. The write ledger (result)
-- records which domain rows a confirm created, so confirm is idempotent and undo knows what to take back.

create table atlas_import_proposal (
    id            uuid         not null default gen_random_uuid(),
    created_by    uuid         not null,
    is_deleted    boolean      not null default false,
    created_at    timestamptz  not null default now(),
    updated_at    timestamptz  not null default now(),
    kind          varchar(24)  not null,
    status        varchar(12)  not null,
    source        jsonb        not null,
    source_sha256 varchar(64)  not null,
    fields        jsonb        not null,
    duplicates    jsonb        not null,
    warnings      jsonb        not null,
    target        varchar(24)  not null,
    result        jsonb,
    history       jsonb        not null,
    expires_at    timestamptz  not null,
    constraint pk_atlas_import_proposal_id primary key (id),
    constraint fk_atlas_import_proposal_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint ck_atlas_import_proposal_status check (status in ('draft', 'confirmed', 'undone', 'discarded', 'failed'))
);
create index idx_atlas_import_proposal_user_created on atlas_import_proposal (created_by, created_at desc) where is_deleted = false;
create index idx_atlas_import_proposal_user_sha on atlas_import_proposal (created_by, source_sha256) where is_deleted = false;
