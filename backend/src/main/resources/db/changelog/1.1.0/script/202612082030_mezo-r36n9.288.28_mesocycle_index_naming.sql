-- Mezociklus életút naming fix (mezo-r36n9.288.28): 202612081400_mezo-r36n9.288.28_mesocycle_paused.sql was released
-- (deployed in v3.65.0) with a ux_-prefixed unique index; released changesets are immutable, so the live schema is
-- renamed here to the uq_ convention (lint-liquibase), and the original file is grandfathered.
alter index ux_mesocycle_one_current rename to uq_mesocycle_one_current;
