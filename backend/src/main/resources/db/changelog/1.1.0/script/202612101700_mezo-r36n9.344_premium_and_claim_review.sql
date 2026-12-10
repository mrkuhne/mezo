-- Premium gate (mezo-r36n9.344): the expert council's nightly AI work runs only for premium accounts.
-- Off by default; the owner account starts premium.
alter table app_user add column premium boolean not null default false;
update app_user set premium = true where role = 'OWNER';
-- When the council last re-examined an ACTIVE claim; null = never (falls back to updated_at for ageing).
alter table character_claim add column reviewed_at timestamp with time zone;
