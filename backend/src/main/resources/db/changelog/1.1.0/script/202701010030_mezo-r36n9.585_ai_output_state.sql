-- mezo-r36n9.585: which facts a stored AI text was written from, and whether one of them may have changed since. No
-- content: only the signature of the facts. A text written before this table existed gets its row on the first run of
-- the freshness job, so nothing is written again because of the deploy. Additive.
-- Rollback: drop table ai_output_state;
create table ai_output_state (
    id           uuid         not null default gen_random_uuid(),
    created_by   uuid         not null,
    ai_feature   varchar(40)  not null,
    period_start date         not null,
    -- what LifeContext signed; null when a source could not be read while the text was written
    fingerprint  varchar(64),
    -- the form of the signature: after it changes the texts are signed again, not written again
    form         varchar(8)   not null,
    written_at   timestamptz  not null default now(),
    -- the last change that may have made the text old; null: nothing to look at
    changed_at   timestamptz,
    -- how many times the text was tried on the owner's day tried_on, for the daily limit
    tried_on     date,
    tries        integer      not null default 0,
    failures     integer      not null default 0,
    constraint pk_ai_output_state_id primary key (id),
    constraint uq_ai_output_state_text unique (created_by, ai_feature, period_start),
    constraint fk_ai_output_state_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade
);
create index idx_ai_output_state_changed on ai_output_state (changed_at) where changed_at is not null;
