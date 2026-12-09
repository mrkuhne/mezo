-- Rutin (mezo-r36n9.317): typical steps a day refine the NEAT factor inside the activity band.
ALTER TABLE biometric_profile ADD COLUMN steps_per_day INTEGER;
ALTER TABLE biometric_profile ADD CONSTRAINT ck_biometric_profile_steps_per_day CHECK (steps_per_day IS NULL OR steps_per_day BETWEEN 1 AND 60000);
