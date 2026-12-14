-- Boop weekly predictions on the phone (mezo-r36n9.457): a number-based weekly prediction remembers last week's value
-- („múlt héten 6,9”) next to its threshold. Null on expert rows and on the retired direction-only weekly rows.
alter table prediction add column baseline_value numeric(8,2);
