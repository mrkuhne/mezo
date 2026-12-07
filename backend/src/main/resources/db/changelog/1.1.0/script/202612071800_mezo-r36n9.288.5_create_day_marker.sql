-- Napi jelölők (bd mezo-r36n9.288.5, plan docs/superpowers/plans/2026-12-07-boop-vilagos-s3-naplo.md §2).
-- Per-day counters the Boop Napló tab taps up: alcohol drinks and caffeine cups. One live row per
-- user + date + kind; the phone sends the whole count (idempotent upsert, last write wins).

create table day_marker (
    id          uuid        not null default gen_random_uuid(),
    created_by  uuid        not null,
    is_deleted  boolean     not null default false,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now(),
    marker_date date        not null,
    kind        varchar(16) not null,
    count       integer     not null,
    constraint pk_day_marker_id primary key (id),
    constraint fk_day_marker_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint ck_day_marker_kind check (kind in ('ALCOHOL', 'CAFFEINE')),
    constraint ck_day_marker_count check (count between 0 and 30)
);
create unique index uq_day_marker_user_date_kind on day_marker (created_by, marker_date, kind) where is_deleted = false;
