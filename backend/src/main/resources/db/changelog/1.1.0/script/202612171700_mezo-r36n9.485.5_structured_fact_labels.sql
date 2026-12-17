-- mezo-r36n9.485.5 (Atlas 2.1): the structured labels of a fact, written only with the structured-extraction switch on.
-- The model proposes them, StructuredFactGate checks and normalises them (code decides); accepting a candidate copies
-- them onto its knowledge fact. Additive, nullable: NULL on every existing row means "unknown" (the 92 production
-- facts keep their behaviour; topic falls back to the owner at read time).
alter table learned_fact add column explicitness varchar(10)
    constraint ck_learned_fact_explicitness check (explicitness in ('explicit', 'inferred'));
alter table learned_fact add column sensitivity varchar(16)
    constraint ck_learned_fact_sensitivity check (sensitivity in ('none', 'relationship', 'health', 'special'));
alter table learned_fact add column topic varchar(16)
    constraint ck_learned_fact_topic check (topic in
        ('edzes', 'etkezes', 'alvas', 'egeszseg', 'kapcsolatok', 'munka', 'szabadido', 'egyeb'));
alter table learned_fact add column confidence varchar(8)
    constraint ck_learned_fact_confidence check (confidence in ('high', 'medium', 'low'));
alter table learned_fact add column duration varchar(10)
    constraint ck_learned_fact_duration check (duration in ('durable', 'temporary'));
alter table learned_fact add column valid_from date;
alter table learned_fact add column valid_to date;
alter table learned_fact add column evidence_quote text;

alter table knowledge_fact add column explicitness varchar(10)
    constraint ck_knowledge_fact_explicitness check (explicitness in ('explicit', 'inferred'));
alter table knowledge_fact add column sensitivity varchar(16)
    constraint ck_knowledge_fact_sensitivity check (sensitivity in ('none', 'relationship', 'health', 'special'));
alter table knowledge_fact add column topic varchar(16)
    constraint ck_knowledge_fact_topic check (topic in
        ('edzes', 'etkezes', 'alvas', 'egeszseg', 'kapcsolatok', 'munka', 'szabadido', 'egyeb'));
alter table knowledge_fact add column confidence varchar(8)
    constraint ck_knowledge_fact_confidence check (confidence in ('high', 'medium', 'low'));
alter table knowledge_fact add column duration varchar(10)
    constraint ck_knowledge_fact_duration check (duration in ('durable', 'temporary'));
