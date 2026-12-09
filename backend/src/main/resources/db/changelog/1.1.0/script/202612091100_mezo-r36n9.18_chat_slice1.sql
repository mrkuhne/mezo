-- Boop "Az egy AI" slice 1 — the chat (mezo-r36n9.18). All additive; the old app keeps working.

-- the answer mode an answer was made in (adaptive | thinking | fast); null on user rows and older answers
alter table ai_message add column answer_mode varchar(16);
alter table ai_message add constraint ck_ai_message_answer_mode
    check (answer_mode is null or answer_mode in ('adaptive', 'thinking', 'fast'));
-- up to three suggested next questions (a jsonb array of strings); null when none
alter table ai_message add column follow_ups jsonb;

-- Boop's tone and two chat switches
alter table companion_preferences add column personality varchar(16) not null default 'default';
alter table companion_preferences add constraint ck_companion_preferences_personality
    check (personality in ('default', 'supportive', 'factual', 'data', 'strict'));
alter table companion_preferences add column steps_open boolean not null default false;
alter table companion_preferences add column follow_ups boolean not null default true;

-- a Boop daily conversation (one per day, not deletable) vs a separate thread; every existing Boop
-- conversation was a daily one
alter table ai_conversation add column daily boolean not null default false;
update ai_conversation set daily = true where channel = 'boop';

-- the chat's middle reaction
alter table message_feedback alter column verdict type varchar(8);
alter table message_feedback drop constraint ck_message_feedback_verdict;
alter table message_feedback add constraint ck_message_feedback_verdict check (verdict in ('up', 'neutral', 'down'));
