-- mezo-r36n9.485.13 (Atlas 4.2): takes back the labels of the one-off labelling run. No text is touched.
-- Turn the labeller off first (MEZO_ATLAS_LABEL_BACKFILL and MEZO_ATLAS_SENSITIVITY_GATE), or it fills them again.
-- Only the rows the run labelled are touched, so labels learned since then stay. All lists: comma separated ids.
--   run_items / run_facts: what the run labelled (note the unlabelled ids before it and compare after it)
--   items_with_topics:     of run_items, those that had topics BEFORE the run (their topics stay)
--   facts_with_sensitivity / facts_with_topic: of run_facts, those that had only that one label before (it stays)
-- psql -v run_items=... -v run_facts=... -v items_with_topics=... -v facts_with_sensitivity=... -v facts_with_topic=... -f ...
update memory_item
   set topics = case when id = any (string_to_array(:'items_with_topics', ',')::uuid[]) then topics else '{}' end,
       sensitivity = null
 where id = any (string_to_array(:'run_items', ',')::uuid[]);
update knowledge_fact
   set sensitivity = case when id = any (string_to_array(:'facts_with_sensitivity', ',')::uuid[]) then sensitivity end,
       topic = case when id = any (string_to_array(:'facts_with_topic', ',')::uuid[]) then topic end
 where id = any (string_to_array(:'run_facts', ',')::uuid[]);
