-- Rutin macro styles (mezo-r36n9.339): two more presets and a protein g/kg override that wins over the tier.
ALTER TABLE diet_settings DROP CONSTRAINT ck_diet_settings_split_preset;
ALTER TABLE diet_settings ADD CONSTRAINT ck_diet_settings_split_preset
    CHECK (split_preset IN ('balanced', 'low_fat', 'low_carb', 'high_carb', 'high_protein', 'keto', 'custom'));
ALTER TABLE diet_settings ADD COLUMN protein_gkg_x10 INTEGER;
ALTER TABLE diet_settings ADD CONSTRAINT ck_diet_settings_protein_gkg_x10
    CHECK (protein_gkg_x10 IS NULL OR protein_gkg_x10 BETWEEN 16 AND 26);
