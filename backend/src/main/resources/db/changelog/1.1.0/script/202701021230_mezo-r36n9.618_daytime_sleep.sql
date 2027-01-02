-- mezo-r36n9.618: a sleep that began and ended on the same day. Kept apart from sleep_log, whose rows are the nights:
-- one live row per date there, read by every average and score.
-- typed: he wrote it in himself, so a sync that replaces the days leaves it there.
-- Rollback: drop table daytime_sleep; (the phone's next sync fills it again)
create table daytime_sleep (
    id          uuid         not null default gen_random_uuid(),
    created_by  uuid         not null,
    is_deleted  boolean      not null default false,
    created_at  timestamptz  not null default now(),
    date        date         not null,
    start_time  time         not null,
    end_time    time         not null,
    asleep_min  integer      not null,
    source_app  varchar(80),
    typed       boolean      not null default false,
    constraint pk_daytime_sleep_id primary key (id),
    constraint fk_daytime_sleep_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint ck_daytime_sleep_times check (end_time > start_time),
    constraint ck_daytime_sleep_asleep_min check (asleep_min > 0)
);
create unique index uq_daytime_sleep_user_date_start on daytime_sleep (created_by, date, start_time) where is_deleted = false;
do $do$
begin
    perform fact_change_attach('daytime_sleep', 'DAYTIME_SLEEP', 'select r.date, r.date');
end
$do$;
