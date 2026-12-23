-- mezo-r36n9.485.13 (Atlas 4.2): takes back the labels of the one-off labelling run. No text is touched.
-- Turn the labeller off first (MEZO_ATLAS_LABEL_BACKFILL and MEZO_ATLAS_SENSITIVITY_GATE), or it fills them again.
--   items_with_topics: comma separated ids of the memories that had topics BEFORE the run (their topics stay)
--   facts_with_labels: comma separated ids of the facts that had a label BEFORE the run (they are left alone)
-- psql -v items_with_topics=... -v facts_with_labels=... -f label_backfill_rollback.sql
update memory_item
   set topics = case when id = any (string_to_array(:'items_with_topics', ',')::uuid[]) then topics else '{}' end,
       sensitivity = null
 where sensitivity is not null;
update knowledge_fact set sensitivity = null, topic = null
 where (sensitivity is not null or topic is not null)
   and not (id = any (string_to_array(:'facts_with_labels', ',')::uuid[]));
