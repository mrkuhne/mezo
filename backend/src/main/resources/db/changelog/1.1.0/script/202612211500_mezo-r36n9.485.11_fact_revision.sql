-- mezo-r36n9.485.11 (Atlas 3.3): the wording a fact had before it was rewritten in place. A replaced, closed or expired
-- fact keeps its own row (superseded_by / valid_to); only the two in-place writers lose the old text: accepting a
-- CORRECT / REFINE proposal and the Tudás editor. Each writes one row here in the transaction of the rewrite.
-- Recorded from the deploy on, whatever the change-history switch says (no reader shows it while the switch is off);
-- forgetting the fact HARD-deletes its rows (ForgetService), and the fk cascade takes them with a purged fact or user.
-- change_kind: corrected | refined (a proposal) | edited (the editor). valid_from_before: the fact's start as it stood.
-- source_candidate_id: the proposal behind a corrected / refined row — only a replay key (no fk: the proposal may be
-- purged while the revision stays).
create table knowledge_fact_revision (
    id                  uuid         not null default gen_random_uuid(),
    fact_id             uuid         not null,
    created_by          uuid         not null,
    text_before         text         not null,
    valid_from_before   date,
    change_kind         varchar(16)  not null,
    source_candidate_id uuid,
    changed_at          timestamptz  not null default now(),
    constraint pk_knowledge_fact_revision_id primary key (id),
    constraint fk_knowledge_fact_revision_fact_id_knowledge_fact_id foreign key (fact_id) references knowledge_fact (id) on delete cascade,
    constraint fk_knowledge_fact_revision_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint ck_knowledge_fact_revision_change_kind check (change_kind in ('corrected', 'refined', 'edited'))
);
create index idx_knowledge_fact_revision_created_by_fact_id on knowledge_fact_revision (created_by, fact_id, changed_at);
-- one revision per proposal and fact: a replayed accept writes nothing twice
create unique index uq_knowledge_fact_revision_fact_candidate on knowledge_fact_revision (fact_id, source_candidate_id)
    where source_candidate_id is not null;
