-- Index naming fix (mezo-r36n9.585): 202612301400_mezo-r36n9.585_fact_change.sql was released (deployed, v3.178.0)
-- with a ux_-prefixed unique index; released changesets are immutable, so the live schema is renamed here to the uq_
-- convention (lint-liquibase), and the original file is grandfathered.
alter index ux_fact_change_once rename to uq_fact_change_once;
