-- mezo-r36n9.485.13 (Atlas 4.2): how sensitive a memory is. The cheap model proposes it in the durable after-write job,
-- Sensitivity's word floor may only raise it. Additive, nullable: NULL means "not labelled" and is judged by the words
-- alone, never read as none. Rollback: alter table memory_item drop column sensitivity;
alter table memory_item add column sensitivity varchar(16)
    constraint ck_memory_item_sensitivity check (sensitivity in ('none', 'relationship', 'health', 'special'));
