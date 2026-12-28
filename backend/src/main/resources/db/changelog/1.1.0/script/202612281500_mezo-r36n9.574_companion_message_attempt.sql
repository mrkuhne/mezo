-- mezo-r36n9.574: how often a daily message (morning, midday, evening) was tried on a day. The cost cap of the paid call:
-- a try is claimed here before the model is asked, so nothing tries more than the configured number of times.
-- Rollback: drop table companion_message_attempt;
create table companion_message_attempt (
    created_by       uuid         not null,
    message_date     date         not null,
    kind             varchar(16)  not null,
    attempts         integer      not null,
    last_attempt_at  timestamptz  not null,
    constraint pk_companion_message_attempt primary key (created_by, message_date, kind)
);
