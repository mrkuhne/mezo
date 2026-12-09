-- Aznapi mozgás (mezo-r36n9.326): the phone's close result, stored at finish so a later re-read can show it.
alter table workout_session add column stars numeric(2,1);
alter table workout_session add column verdict varchar(40);
alter table workout_session add constraint ck_workout_session_stars check (stars is null or (stars >= 0.5 and stars <= 5));
