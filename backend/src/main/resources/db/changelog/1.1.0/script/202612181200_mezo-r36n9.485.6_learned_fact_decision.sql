-- mezo-r36n9.485.6 (Atlas 2.2): the decision engine's verdict on a chat candidate, written only with the
-- decision-engine switch on. Code decides the action (the LLM only labels the relation to a neighbour); the reason is a
-- short code string (e.g. 'vector:0.91+label:REFINEMENT') for the admin explorer and the eval, never user text.
-- target_fact_id generalises replaces_fact_id for CORRECT / REFINE / ARCHIVE (replaces_fact_id stays the SUPERSEDE
-- link, unchanged); loose ref like promoted_fact_id. support_count: how many turns said the same pending thing (MERGE).
-- previous_text: on accepting a CORRECT / REFINE the target's text before the in-place rewrite (the fact's history).
-- Additive: NULL / 1 on every existing row means "decided by the pre-2.2 path".
alter table learned_fact add column decision varchar(24)
    constraint ck_learned_fact_decision check (decision in
        ('CREATE', 'SUPERSEDE', 'CORRECT', 'REFINE', 'ARCHIVE', 'REQUEST_CONFIRMATION'));
alter table learned_fact add column decision_reason varchar(120);
alter table learned_fact add column target_fact_id uuid
    constraint fk_learned_fact_target_fact_id_knowledge_fact_id references knowledge_fact (id) on delete set null;
alter table learned_fact add column support_count integer not null default 1
    constraint ck_learned_fact_support_count check (support_count >= 1);
alter table learned_fact add column previous_text text;
