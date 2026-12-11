-- Szokások (mezo-r36n9.397): when a chain was paused, so a paused day is skipped in the streak, never a miss.
-- resumed_on is null while the pause runs; [paused_on, resumed_on) is the skipped span.
create table habit_chain_pause (
    id          uuid        not null default gen_random_uuid(),
    created_by  uuid        not null,
    is_deleted  boolean     not null default false,
    created_at  timestamptz not null default now(),
    chain_id    uuid        not null,
    paused_on   date        not null,
    resumed_on  date,
    constraint pk_habit_chain_pause_id primary key (id),
    constraint fk_habit_chain_pause_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint fk_habit_chain_pause_chain_id_habit_chain_id foreign key (chain_id) references habit_chain (id) on delete cascade,
    constraint ck_habit_chain_pause_span check (resumed_on is null or resumed_on >= paused_on)
);

create index idx_habit_chain_pause_created_by on habit_chain_pause (created_by) where is_deleted = false;
create unique index uq_habit_chain_pause_open on habit_chain_pause (chain_id) where resumed_on is null and is_deleted = false;
