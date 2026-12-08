-- Learned food aliases (bd mezo-r36n9.303, plan docs/superpowers/plans/2026-12-08-boop-etel-ai-naplozas.md Task 2).
-- What the owner SAID ("alma") -> the pantry item or recipe he kept in a saved AI draft. Exactly one of
-- pantry_item_id / recipe_id is set; uses counts how often the pairing was confirmed.

create table food_alias (
    id             uuid        not null default gen_random_uuid(),
    created_by     uuid        not null,
    is_deleted     boolean     not null default false,
    created_at     timestamptz not null default now(),
    said_key       text        not null,
    pantry_item_id uuid        null,
    recipe_id      uuid        null,
    uses           integer     not null default 1,
    last_used_at   timestamptz not null default now(),
    constraint pk_food_alias_id primary key (id),
    constraint fk_food_alias_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade,
    constraint fk_food_alias_pantry_item_id foreign key (pantry_item_id) references pantry_item (id) on delete cascade,
    constraint fk_food_alias_recipe_id foreign key (recipe_id) references recipe (id) on delete cascade,
    constraint ck_food_alias_one_target check ((pantry_item_id is null) <> (recipe_id is null)),
    constraint ck_food_alias_uses check (uses >= 1)
);
-- A plain unique over nullable columns would treat NULLs as distinct; coalesce folds the two arms into one key.
create unique index uq_food_alias_owner_said_target
    on food_alias (created_by, said_key, coalesce(pantry_item_id, recipe_id)) where is_deleted = false;
create index idx_food_alias_owner_said on food_alias (created_by, said_key) where is_deleted = false;
