-- Szakértők S1 (mezo-r36n9.362): the owner's last answer on an expert opinion (drives the 60-day re-ask gap) and the
-- one-card-per-day pick of the Ma row.
alter table character_claim add column answered_at timestamp with time zone;

create table character_szakertok_day (
    id uuid not null default gen_random_uuid(),
    created_by uuid not null,
    is_deleted boolean not null default false,
    created_at timestamp with time zone not null default now(),
    day date not null,
    kind varchar(20) not null,
    ref_id uuid,
    expert_key varchar(40),
    constraint pk_character_szakertok_day primary key (id),
    constraint fk_character_szakertok_day_created_by foreign key (created_by) references app_user (id) on delete cascade,
    constraint uq_character_szakertok_day_created_by_day unique (created_by, day),
    constraint ck_character_szakertok_day_kind check (kind in
        ('EXPERIMENT_RESULT', 'PREDICTION_RESULT', 'EXPERIMENT_OFFER', 'PREDICTION_NEW', 'CONFIRM'))
);
