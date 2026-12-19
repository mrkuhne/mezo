-- mezo-r36n9.485.10 (Atlas 3.2, switch background-synthesis): what each background step last saw. A step asks "did my
-- input change since I last ran for this scope?" and writes the digest of its input together with its output, so an
-- unchanged night costs no model call and a rerun changes nothing. Never any user text here: input_digest is a
-- SHA-256 (or, for the ended-fact sweep, the last swept day). step: 'week_summary' / 'month_summary' (scope = the
-- period's first day), 'fact_merge' (scope = category#chunk), 'ended_facts' (scope = '-').
create table memory_synthesis_state (
    created_by   uuid         not null,
    step         varchar(32)  not null,
    scope_key    varchar(64)  not null,
    input_digest varchar(64)  not null,
    done_at      timestamptz  not null default now(),
    constraint pk_memory_synthesis_state primary key (created_by, step, scope_key),
    constraint fk_memory_synthesis_state_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade
);
-- the digest of the day's data the summary was written from; NULL = written before 3.2 (the first synthesis night
-- only takes stock: it stores the digest and rewrites nothing)
alter table daily_summary add column input_digest varchar(64);
