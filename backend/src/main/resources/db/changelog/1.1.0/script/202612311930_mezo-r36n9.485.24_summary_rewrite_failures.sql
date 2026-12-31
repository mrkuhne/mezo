-- mezo-r36n9.485.24 (forget-complete): a summary a forget hid is written again until it succeeds. Without a count, one
-- that never succeeds would be paid for every night and keep its week and month hidden for good. Counted at most once a
-- day, on the hidden row; written only while the forget-complete switch is on. Additive, 0 / null for every existing row.
alter table daily_summary add column rewrite_failures smallint not null default 0;
alter table daily_summary add column rewrite_failed_on date;
alter table period_summary add column rewrite_failures smallint not null default 0;
alter table period_summary add column rewrite_failed_on date;
