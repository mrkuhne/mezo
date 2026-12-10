-- Szakértők S2 (mezo-r36n9.362.2): the council's experiments. An expert proposes a 14-day experiment (source
-- 'council'), the owner ticks Igen/Nem per day, code closes it with a result rule and he keeps or drops it.
alter table experiment add column expert_key varchar(40);
alter table experiment add column source_claim_id uuid;
alter table experiment add column ask_text varchar(80);
alter table experiment add column verdict varchar(12);
alter table experiment add column yes_mean numeric(6,2);
alter table experiment add column no_mean numeric(6,2);
alter table experiment add column yes_days smallint;
alter table experiment add column no_days smallint;
alter table experiment add column decision varchar(8);
alter table experiment add column extended boolean not null default false;
alter table experiment add column decided_at timestamp with time zone;

alter table experiment drop constraint ck_experiment_source;
alter table experiment add constraint ck_experiment_source check (source in ('proposal', 'diagnosis', 'council'));
alter table experiment add constraint ck_experiment_verdict
    check (verdict is null or verdict in ('better', 'worse', 'same', 'insufficient'));
alter table experiment add constraint ck_experiment_decision check (decision is null or decision in ('kept', 'dropped'));

create table experiment_day (
    id uuid not null default gen_random_uuid(),
    created_by uuid not null,
    is_deleted boolean not null default false,
    created_at timestamp with time zone not null default now(),
    experiment_id uuid not null,
    day date not null,
    did boolean not null,
    updated_at timestamp with time zone not null default now(),
    constraint pk_experiment_day primary key (id),
    constraint fk_experiment_day_created_by foreign key (created_by) references app_user (id) on delete cascade,
    constraint fk_experiment_day_experiment_id foreign key (experiment_id) references experiment (id) on delete cascade,
    constraint uq_experiment_day_experiment_id_day unique (experiment_id, day)
);
create index idx_experiment_day_experiment_id on experiment_day (experiment_id);
