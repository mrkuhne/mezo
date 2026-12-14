-- mezo-r36n9.458: paid tiers + Boop credit. Credits are integer tenths (124 = 12,4).
-- credit_account: one row per account — its tier and its balance (the row lock every spend takes).
create table credit_account (
    user_id                       uuid         not null,
    tier                          varchar(8)   not null,
    tier_comped                   boolean      not null default false,
    cycle_anchor                  date         not null default current_date,
    pending_tier                  varchar(8),
    subscription_product          varchar(64),
    subscription_expires_at       timestamptz,
    apple_original_transaction_id varchar(64),
    balance_tenths                integer      not null default 0,
    debt_tenths                   integer      not null default 0,
    created_at                    timestamptz  not null default now(),
    updated_at                    timestamptz  not null default now(),
    constraint pk_credit_account_user_id primary key (user_id),
    constraint fk_credit_account_user_id_app_user_id foreign key (user_id) references app_user (id) on delete cascade,
    constraint ck_credit_account_tier check (tier in ('FREE', 'PLUS', 'PRO')),
    constraint ck_credit_account_pending_tier check (pending_tier is null or pending_tier in ('FREE', 'PLUS', 'PRO')),
    constraint ck_credit_account_balance check (balance_tenths >= 0),
    constraint ck_credit_account_debt check (debt_tenths >= 0)
);

-- credit_ledger: append-only; every balance change is one row, idempotent per (account, source_key).
create table credit_ledger (
    id             uuid         not null default gen_random_uuid(),
    created_by     uuid         not null,
    is_deleted     boolean      not null default false,
    created_at     timestamptz  not null default now(),
    amount_tenths  integer      not null,
    kind           varchar(16)  not null,
    feature        varchar(32),
    source_key     varchar(128) not null,
    balance_after  integer      not null,
    constraint pk_credit_ledger_id primary key (id),
    constraint fk_credit_ledger_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint uq_credit_ledger_source unique (created_by, source_key),
    constraint ck_credit_ledger_kind check (kind in ('GRANT', 'EARN', 'BUY', 'SPEND', 'WITHHOLD', 'REFUND', 'ADJUST'))
);
create index idx_credit_ledger_user_created on credit_ledger (created_by, created_at);

-- feature_usage: how many of a tier's allowance were used in one period, plus bought extras for that period.
create table feature_usage (
    id            uuid         not null default gen_random_uuid(),
    created_by    uuid         not null,
    is_deleted    boolean      not null default false,
    created_at    timestamptz  not null default now(),
    updated_at    timestamptz  not null default now(),
    feature       varchar(32)  not null,
    period_start  date         not null,
    used          integer      not null default 0,
    extra         integer      not null default 0,
    constraint pk_feature_usage_id primary key (id),
    constraint fk_feature_usage_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint uq_feature_usage_period unique (created_by, feature, period_start)
);

-- D6 (owner, 2026-12-14, „most mindenki Pro-t kap”): every existing account is a comped Pro.
insert into credit_account (user_id, tier, tier_comped, cycle_anchor)
select id, 'PRO', true, current_date from app_user;
