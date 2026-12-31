-- mezo-r36n9.595: Atlas's written evaluation of one night, made once per night (night_key = what the night looks like).
-- Rollback: drop table boop_night_review;
create table boop_night_review (
    id           uuid         not null default gen_random_uuid(),
    created_by   uuid         not null,
    is_deleted   boolean      not null default false,
    created_at   timestamptz  not null default now(),
    date         date         not null,
    payload      jsonb        not null,
    night_key    varchar(64)  not null,
    ai_words     boolean      not null,
    generated_at timestamptz  not null,
    constraint pk_boop_night_review_id primary key (id),
    constraint fk_boop_night_review_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade
);
create unique index uq_boop_night_review_user_date on boop_night_review (created_by, date) where is_deleted = false;
