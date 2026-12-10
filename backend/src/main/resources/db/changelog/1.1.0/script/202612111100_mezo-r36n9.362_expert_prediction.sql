-- Szakértők S3 (mezo-r36n9.362.3): code-judged predictions made by an expert. A prediction row with expert_key set is
-- an expert's („az Edződ jósol”): metric_key + target_op/target_value on valid_from..valid_to (daily mean), an optional
-- condition read on condition_day. Status gains 'expired' (condition false, or no data after the grace — never counts).
alter table prediction add column expert_key varchar(40);
alter table prediction add column source_claim_id uuid;
alter table prediction add column target_op varchar(2);
alter table prediction add column target_value numeric(8,2);
alter table prediction add column condition_metric varchar(40);
alter table prediction add column condition_op varchar(2);
alter table prediction add column condition_value numeric(8,2);
alter table prediction add column condition_day date;
alter table prediction add column resolved_at timestamp with time zone;

alter table prediction drop constraint ck_prediction_status;
alter table prediction add constraint ck_prediction_status
    check (status in ('pending', 'validated', 'missed', 'expired'));
alter table prediction add constraint ck_prediction_target_op check (target_op is null or target_op in ('lt', 'gt'));
alter table prediction add constraint ck_prediction_condition_op
    check (condition_op is null or condition_op in ('lt', 'gt'));

create index idx_prediction_created_by_expert_key on prediction (created_by, expert_key)
    where is_deleted = false and expert_key is not null;
