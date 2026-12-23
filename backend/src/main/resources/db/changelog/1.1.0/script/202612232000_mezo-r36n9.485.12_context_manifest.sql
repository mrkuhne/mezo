-- Atlas 4.1 (mezo-r36n9.485.12): what an answer was given, in numbers and ids only (never a text).
-- Additive and nullable: null = answered with the context-budget switch off, or before it existed.
alter table ai_message add column context_manifest jsonb;
comment on column ai_message.context_manifest is
    'Depth, characters and counts per prompt block, ids and short hashes of the supplied facts and memories. No text.';
