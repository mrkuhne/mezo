-- mezo-r36n9.485.3 (Atlas 1.3): the semantic relearn guard. A forget's veto also keeps the embedding of the forgotten
-- text (one generation, named by embedding_version), so a PARAPHRASE of it said later is not learned again; the exact
-- text key stays the first check. Written only while the forget-v2 switch is on. Additive, nullable, empty for every
-- existing row (production has 0 veto rows).
alter table memory_forget_veto add column embedding vector(768);
alter table memory_forget_veto add column embedding_version varchar(80);
