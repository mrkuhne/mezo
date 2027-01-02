-- One source of the day (mezo-r36n9.585): what the owner logged, edited or deleted, and for which day. Append-only and
-- filled by database triggers, so no write path (service, import, repair) can forget it; the app's texts and caches
-- learn from here that they went old. The rows carry no value of the record itself.
create table fact_change (
    id            bigint       generated always as identity,
    created_by    uuid         not null,
    fact_type     varchar(40)  not null, -- a FactType, or 'standing.' and a StandingType
    day_from      date,                  -- null: no particular day (a weekly slot, a new goal)
    day_to        date,                  -- null with a day_from: open-ended (a recovery period that still lasts)
    changed_at    timestamptz  not null default now(),
    changed_in    xid8         not null default pg_current_xact_id(),
    processed_at  timestamptz,
    constraint pk_fact_change primary key (id),
    constraint fk_fact_change_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade
);
-- One transaction says one thing once; two transactions never meet here, so a save never waits for another.
create unique index ux_fact_change_once on fact_change (changed_in, created_by, fact_type, day_from, day_to)
    nulls not distinct where processed_at is null;
create index idx_fact_change_owner_day on fact_change (created_by, day_from);

-- The owner's day of an instant. A trigger cannot read the app's setting: FactChangeSignalIT checks that they agree.
create function owner_day(at timestamptz) returns date language sql stable as $fn$
    select (at at time zone 'Europe/Budapest')::date
$fn$;

-- Arguments: the fact type; a query that gives (day_from, day_to) for the row "r"; the columns that are not the
-- owner's data. An update counts only the rows that differ, and says both the old day and the new one.
create function fact_change_note() returns trigger language plpgsql as $fn$
declare
    ignored constant text[] := array['updated_at'] || string_to_array(TG_ARGV[2], ',');
    old_side constant text := 'select r.created_by, d.day_from, d.day_to from old_rows r cross join lateral ('
        || TG_ARGV[1] || ') d(day_from, day_to)';
    new_side constant text := 'select r.created_by, d.day_from, d.day_to from new_rows r cross join lateral ('
        || TG_ARGV[1] || ') d(day_from, day_to)';
    changed text;
begin
    if TG_OP = 'INSERT' then
        changed := new_side;
    elsif TG_OP = 'DELETE' then
        changed := old_side;
    else
        changed := old_side || ' where not exists (select 1 from new_rows o where to_jsonb(o) - $2 = to_jsonb(r) - $2)'
            || ' union all '
            || new_side || ' where not exists (select 1 from old_rows o where to_jsonb(o) - $2 = to_jsonb(r) - $2)';
    end if;
    -- a user being deleted takes the records along: nothing to tell any more
    execute 'insert into fact_change (created_by, fact_type, day_from, day_to)'
        || ' select distinct c.created_by, $1, c.day_from, c.day_to from (' || changed || ') c'
        || ' where exists (select 1 from app_user u where u.id = c.created_by) on conflict do nothing'
        using TG_ARGV[0], ignored;
    return null;
end
$fn$;

-- Connects a table: three triggers (PostgreSQL allows one event each when the changed rows are read), and the time of
-- the newest record per day as a first, already processed entry, so nothing logged before today looks unlogged.
create function fact_change_attach(source regclass, fact_type text, days text, ignored text default '')
    returns void language plpgsql as $fn$
declare
    name constant text := 'trg_fact_change_' || replace(lower(fact_type), '.', '_');
    call constant text := format('for each statement execute function fact_change_note(%L, %L, %L)',
        fact_type, days, ignored);
begin
    execute format('create trigger %I after insert on %s referencing new table as new_rows %s',
        name || '_ins', source, call);
    execute format('create trigger %I after update on %s referencing old table as old_rows new table as new_rows %s',
        name || '_upd', source, call);
    execute format('create trigger %I after delete on %s referencing old table as old_rows %s',
        name || '_del', source, call);
    execute format('insert into fact_change (created_by, fact_type, day_from, day_to, changed_at, processed_at)'
        || ' select r.created_by, %L, d.day_from, d.day_to, max(r.created_at), now()'
        || ' from %s r cross join lateral (%s) d(day_from, day_to)'
        -- not every table has a key to the user: a row left behind must not stop the migration
        || ' where exists (select 1 from app_user u where u.id = r.created_by)'
        || ' and (to_jsonb(r) ->> ''is_deleted'') is distinct from ''true'''
        || ' group by r.created_by, d.day_from, d.day_to', fact_type, source, days);
end
$fn$;
