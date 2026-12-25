-- mezo-r36n9.485.16 (Atlas 5.1, switch memory-health): one row per run of the memory health check. A system table:
-- no owner column, and never any memory text — signals holds keys, levels and numbers only. Rows older than 90 days
-- are hard-deleted by the check itself. fallbacks: recalls since the previous check that answered from facts only.
-- Rollback: drop table memory_health_check;
create table memory_health_check (
    id          uuid         not null default gen_random_uuid(),
    checked_at  timestamptz  not null default clock_timestamp(),
    status      varchar(8)   not null,
    canary_ok   boolean      not null,
    canary_ms   integer,
    fallbacks   integer      not null default 0,
    signals     jsonb        not null,
    constraint pk_memory_health_check_id primary key (id),
    constraint ck_memory_health_check_status check (status in ('green', 'yellow', 'red'))
);
create index idx_memory_health_check_checked_at on memory_health_check (checked_at desc);
