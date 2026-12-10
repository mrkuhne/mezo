-- "Így van" (mezo-r36n9.319): when the owner last confirmed a fact is still true; null = never.
alter table knowledge_fact add column owner_confirmed_at timestamp with time zone;
