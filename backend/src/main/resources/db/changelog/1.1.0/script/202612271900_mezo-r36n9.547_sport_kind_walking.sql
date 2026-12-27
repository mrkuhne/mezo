-- 202612271900_mezo-r36n9.547_sport_kind_walking.sql
-- A walk becomes the thirteenth sport kind (owner 2026-12-27, „Mozgást észleltem"): the log, the weekly slots and the
-- one-off events all take it. Pure widening of the three CHECKs — every existing row stays valid, no row is rewritten.

ALTER TABLE sport_session DROP CONSTRAINT ck_sport_session_sport;
ALTER TABLE sport_session ADD CONSTRAINT ck_sport_session_sport CHECK (sport IN (
    'volleyball', 'cross', 'trx', 'bike', 'swim', 'football',
    'basketball', 'tennis', 'hike', 'running', 'yoga', 'walking', 'other'));

ALTER TABLE sport_schedule_slot DROP CONSTRAINT ck_sport_schedule_slot_sport;
ALTER TABLE sport_schedule_slot ADD CONSTRAINT ck_sport_schedule_slot_sport CHECK (sport IN (
    'volleyball', 'cross', 'trx', 'bike', 'swim', 'football',
    'basketball', 'tennis', 'hike', 'running', 'yoga', 'walking', 'other'));

ALTER TABLE sport_event DROP CONSTRAINT ck_sport_event_sport;
ALTER TABLE sport_event ADD CONSTRAINT ck_sport_event_sport CHECK (sport IN (
    'volleyball', 'cross', 'trx', 'bike', 'swim', 'football',
    'basketball', 'tennis', 'hike', 'running', 'yoga', 'walking', 'other'));
