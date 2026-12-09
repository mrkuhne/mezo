-- Boop chat 1b — photo sending (mezo-r36n9.313). Additive; rollback = drop both columns.

-- the stored_image ids sent with a user question (a jsonb array of uuid strings, at most 4); null when none
alter table ai_message add column photo_ids jsonb;
-- a short description of those photos, written in the background after the answer; earlier turns'
-- history carries it instead of the bytes
alter table ai_message add column photo_note text;
