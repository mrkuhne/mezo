-- mezo-r36n9.634: the night's own figures and tonight's bedtime apart from the evening, so the written words can stay
-- on the page while new ones are made after only the evening changed. Null on older rows: they are treated as before.
-- Rollback: alter table boop_night_review drop column night_part;
alter table boop_night_review add column night_part varchar(64);
