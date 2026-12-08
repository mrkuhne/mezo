-- Mezociklus szüneteltetése (bd mezo-r36n9.288.28, spec docs/superpowers/specs/2026-12-08-boop-mezociklus-eletut-design.md §6.1).
-- A run can be paused: status 'paused' plus the day it stopped and the meso-week it stopped in (resume restarts that
-- week from its first day by shifting the dates by whole weeks). At most one active-or-paused run per user.
ALTER TABLE mesocycle DROP CONSTRAINT ck_mesocycle_status;
ALTER TABLE mesocycle ADD CONSTRAINT ck_mesocycle_status CHECK (status IN ('active','planned','archived','paused'));
ALTER TABLE mesocycle ADD COLUMN paused_on date;
ALTER TABLE mesocycle ADD COLUMN paused_week int;
CREATE UNIQUE INDEX ux_mesocycle_one_current ON mesocycle (created_by)
    WHERE is_deleted = false AND status IN ('active','paused');
