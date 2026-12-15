-- mezo-r36n9.485.2 (Atlas 1.2): the current knowledge fact a chat candidate proposes to replace ("ezt váltja").
-- The extractor only PROPOSES it (code validates owner, category and that the fact is still current); accepting the
-- candidate supersedes that fact, rejecting it changes nothing. Loose ref like promoted_fact_id: a fact deleted
-- meanwhile simply nulls it. Additive, nullable, empty for every existing row.
alter table learned_fact add column replaces_fact_id uuid
    constraint fk_learned_fact_replaces_fact_id_knowledge_fact_id references knowledge_fact (id) on delete set null;
