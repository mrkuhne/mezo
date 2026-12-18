-- mezo-r36n9.485.7 (Atlas 2.3): risk-based auto-learning and the explicit „jegyezd meg”, written only with the
-- auto-learn / explicit-remember switches on. A chat candidate the code persisted by itself carries user_decision
-- 'auto' (the inbox and the dedupe set read user_decision IS NULL, so it never waits for a yes); the fact it became is
-- stamped with when and why: auto_learned_kind 'auto' = the risk policy, 'remember' = the owner asked for it. The
-- owner sees both (chat chip, Tudás source chip) and undoes them with the existing forget (a tombstone).
-- Additive: NULL on every existing row means "the owner decided it" (or it predates 2.3).
alter table learned_fact drop constraint ck_learned_fact_user_decision;
alter table learned_fact add constraint ck_learned_fact_user_decision
    check (user_decision in ('accept', 'reject', 'refine', 'auto'));
alter table knowledge_fact add column auto_learned_at timestamptz;
alter table knowledge_fact add column auto_learned_kind varchar(12)
    constraint ck_knowledge_fact_auto_learned_kind check (auto_learned_kind in ('auto', 'remember'));
