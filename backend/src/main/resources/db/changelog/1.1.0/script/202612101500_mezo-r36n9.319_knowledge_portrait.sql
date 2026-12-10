-- "Mit tud rólam Boop" (mezo-r36n9.319): the stored portrait — one row per user. text is the 3-4
-- sentence Boop-voice paragraph; groups the topic shelves (jsonb array of {topic,name,art,factIds});
-- input_digest maps fact id -> sha of its text at generation time, fingerprint is the sha of the whole
-- input (facts + people). Regenerated on read when the fingerprint moved (PortraitRefreshRule).
create table knowledge_portrait (
    user_id uuid not null,
    text text,
    groups jsonb not null default '[]'::jsonb,
    input_digest jsonb not null default '{}'::jsonb,
    fingerprint varchar(64) not null,
    generated_at timestamp with time zone not null,
    constraint pk_knowledge_portrait primary key (user_id),
    constraint fk_knowledge_portrait_user_id_app_user_id foreign key (user_id) references app_user (id) on delete cascade
);
