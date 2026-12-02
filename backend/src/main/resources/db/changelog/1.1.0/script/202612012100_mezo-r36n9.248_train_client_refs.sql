-- Idempotent workout sets (mezo-r36n9.248) and sport sessions (mezo-r36n9.216): a save whose answer was lost is sent
-- again by the phone's outbox with the same client_ref, and must not be stored twice. Unlike the meal index this one
-- covers soft-deleted rows too: a late repeat must not bring back what he deleted. Existing rows and writes without
-- a ref stay outside the partial index.
alter table exercise_set add column client_ref uuid;
create unique index uq_exercise_set_created_by_client_ref on exercise_set (created_by, client_ref)
    where client_ref is not null;

alter table sport_session add column client_ref uuid;
create unique index uq_sport_session_created_by_client_ref on sport_session (created_by, client_ref)
    where client_ref is not null;
