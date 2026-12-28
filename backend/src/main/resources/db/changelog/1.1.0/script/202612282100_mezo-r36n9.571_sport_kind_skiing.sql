-- 202612282100_mezo-r36n9.571_sport_kind_skiing.sql
-- Skiing becomes the fourteenth sport kind (owner 2026-12-28, „Igen, legyen külön"): the log, the weekly slots and the
-- one-off events all take it. Pure widening of the three CHECKs — every existing row stays valid, no row is rewritten.

ALTER TABLE sport_session DROP CONSTRAINT ck_sport_session_sport;
ALTER TABLE sport_session ADD CONSTRAINT ck_sport_session_sport CHECK (sport IN (
    'volleyball', 'cross', 'trx', 'bike', 'swim', 'football',
    'basketball', 'tennis', 'hike', 'running', 'yoga', 'walking', 'skiing', 'other'));

ALTER TABLE sport_schedule_slot DROP CONSTRAINT ck_sport_schedule_slot_sport;
ALTER TABLE sport_schedule_slot ADD CONSTRAINT ck_sport_schedule_slot_sport CHECK (sport IN (
    'volleyball', 'cross', 'trx', 'bike', 'swim', 'football',
    'basketball', 'tennis', 'hike', 'running', 'yoga', 'walking', 'skiing', 'other'));

ALTER TABLE sport_event DROP CONSTRAINT ck_sport_event_sport;
ALTER TABLE sport_event ADD CONSTRAINT ck_sport_event_sport CHECK (sport IN (
    'volleyball', 'cross', 'trx', 'bike', 'swim', 'football',
    'basketball', 'tennis', 'hike', 'running', 'yoga', 'walking', 'skiing', 'other'));
