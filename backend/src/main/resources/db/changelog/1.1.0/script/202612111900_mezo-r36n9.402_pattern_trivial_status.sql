-- mezo-r36n9.402: `trivial` — a hypothesis whose test plan is true by construction (same-night
-- bedtime/wake-up/duration, calories vs macros, a series vs its derived series), retired by the
-- nightly pass. Terminal like `forgotten`; the row keeps its hypothesis key so it is never re-proposed.
alter table pattern drop constraint ck_pattern_status;
alter table pattern add constraint ck_pattern_status
    check (status in ('proposed', 'monitoring', 'confirmed', 'rejected', 'refuted', 'dormant', 'forgotten', 'trivial'));

alter table pattern_event drop constraint ck_pattern_event_kind;
alter table pattern_event add constraint ck_pattern_event_kind
    check (kind in ('snapshot', 'confirmed', 'monitoring', 'rejected', 'reinforced', 'promoted',
                    'observation', 'evidence', 'user_reply', 'revised', 'refuted', 'dormant', 'trivial'));
