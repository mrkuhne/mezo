-- Boop chat 1c naming fix (mezo-r36n9.314): 202612101500_mezo-r36n9.314_chat_files.sql was released (deployed) with
-- inline primary / foreign keys and an ix_ index; released changesets are immutable, so the live schema is renamed
-- here to the pk_ / fk_ / idx_ convention (lint-liquibase), and the original file is grandfathered.
alter table chat_file rename constraint chat_file_pkey to pk_chat_file_id;
alter table chat_file rename constraint chat_file_created_by_fkey to fk_chat_file_created_by;
alter index ix_chat_file_owner_conversation rename to idx_chat_file_owner_conversation;
alter table chat_photo_upload rename constraint chat_photo_upload_pkey to pk_chat_photo_upload_image_id;
alter table chat_photo_upload rename constraint chat_photo_upload_created_by_fkey to fk_chat_photo_upload_created_by;
