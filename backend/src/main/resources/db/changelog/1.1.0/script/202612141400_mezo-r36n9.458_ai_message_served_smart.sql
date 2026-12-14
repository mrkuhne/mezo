-- mezo-r36n9.458 (D7): whether the smart model made an answer (the tiny mark in the chat).
-- Null on user rows and on answers written before this column; the API falls back to answer_mode.
alter table ai_message add column served_smart boolean;
