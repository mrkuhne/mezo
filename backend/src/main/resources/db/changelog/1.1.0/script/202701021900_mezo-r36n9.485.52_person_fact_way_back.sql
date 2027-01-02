-- mezo-r36n9.485.52: why and when a person fact was switched off, so Atlas can offer it back. Null on the rows that
-- were already off: nobody knows whether he took them back himself, so they are never offered.
alter table person_fact
 add column retired_at timestamptz,
 add column retired_how varchar(16),
 add column retired_by_ref varchar(64),
 add column replaced_by_id uuid,
 add column kept_at timestamptz,
 add constraint ck_person_fact_retired_how check(retired_how in ('replaced','retracted','undone')),
 add constraint fk_person_fact_replaced_by_id foreign key(replaced_by_id) references person_fact(id) on delete set null;
