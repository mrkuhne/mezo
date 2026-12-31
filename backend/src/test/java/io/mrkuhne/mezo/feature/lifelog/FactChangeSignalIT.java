package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.config.OwnerZoneProperties;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

/**
 * Guard G2 of the common source (mezo-r36n9.585, spec §6): whatever is written into a table of a {@link FactType} or a
 * {@link StandingType} is noted for the right day, whoever writes it. A new table fails here until it is connected with
 * {@code fact_change_attach}. The rows are made from the table's own columns and its constraints are taken off inside
 * the rolled-back transaction, so a table needs no test data of its own.
 */
@Transactional
class FactChangeSignalIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 10);
    private static final LocalDate LATER = DAY.plusDays(3);

    /** A weekly slot belongs to no day; a change of it concerns every one. */
    private static final Set<String> UNDATED = Set.of("gym_schedule_slot", "sport_schedule_slot");

    /** What a row of the table hangs on: its day is the day of that row. */
    private static final Map<String, String> PARENT = Map.of("meal_item", "meal", "exercise", "workout_session",
        "exercise_set", "workout_session", "exercise_feedback", "workout_session", "check_in_snapshot", "check_in");

    /** Written by the app on the owner's record: rewriting it is not news about the day. */
    private static final Map<String, Set<String>> NOT_THE_OWNERS = Map.of("meal", Set.of("breakdown", "score"),
        "day_close", Set.of("boop_line", "boop_line_hash"), "mention", Set.of("tone"));

    @Autowired private JdbcTemplate jdbc;
    @Autowired private OwnerZoneProperties zone;
    @Autowired private UserPopulator users;

    private UUID owner;

    record Signal(String type, LocalDate from, LocalDate to) {}

    @BeforeEach
    void anOwner() {
        owner = users.createUser().getId();
    }

    static Stream<Arguments> factTables() {
        return Arrays.stream(FactType.values())
            .flatMap(type -> type.tables().stream().sorted().map(table -> Arguments.of(table, type.name())));
    }

    static Stream<Arguments> standingTables() {
        return Arrays.stream(StandingType.values())
            .flatMap(type -> type.tables().stream().sorted().map(table -> Arguments.of(table, "standing." + type)));
    }

    // ---- every table with something the owner logs, plans or leaves out

    @ParameterizedTest(name = "{0}")
    @MethodSource("factTables")
    void insertSignals(String table, String type) {
        row(table);

        assertThat(signals()).contains(signal(table, type, DAY));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("factTables")
    void editSignals(String table, String type) {
        UUID id = row(table);

        for (Column column : columns(table)) {
            if (Set.of("id", "created_by", "updated_at").contains(column.name()) || column.isDay()
                || NOT_THE_OWNERS.getOrDefault(table, Set.of()).contains(column.name())) {
                continue;
            }
            String before = jdbc.queryForObject("select " + column.name() + "::text from " + table + " where id = ?",
                String.class, id);
            forgetSignals();
            set(table, id, column, String.valueOf(column.otherValue()).equals(before) ? column.value() : column.otherValue());
            assertThat(signals()).as(table + "." + column.name()).contains(signal(table, type, DAY));
            set(table, id, column, before);
        }
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("factTables")
    void softDeleteSignals(String table, String type) {
        UUID id = row(table);
        if (columns(table).stream().noneMatch(c -> c.name().equals("is_deleted"))) {
            return;
        }
        forgetSignals();

        jdbc.update("update " + table + " set is_deleted = true where id = ?", id);

        assertThat(signals()).contains(signal(table, type, DAY));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("factTables")
    void hardDeleteSignals(String table, String type) {
        UUID id = row(table);
        forgetSignals();

        jdbc.update("delete from " + table + " where id = ?", id);

        assertThat(signals()).contains(signal(table, type, DAY));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("factTables")
    void moveSignalsBothDays(String table, String type) {
        if (UNDATED.contains(table) || PARENT.containsKey(table)) {
            return;
        }
        UUID id = row(table);
        forgetSignals();

        List<Column> days = columns(table).stream().filter(Column::isDay).toList();
        jdbc.update("update " + table + " set "
            + days.stream().map(c -> c.name() + " = " + c.placeholder()).collect(Collectors.joining(", ")) + " where id = ?",
            Stream.concat(days.stream().map(c -> c.valueOn(LATER)), Stream.of(id)).toArray());

        assertThat(signals()).contains(signal(table, type, DAY), signal(table, type, LATER));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("factTables")
    void sameValuesAreSilent(String table, String type) {
        UUID id = row(table);
        forgetSignals();
        boolean stamped = columns(table).stream().anyMatch(c -> c.name().equals("updated_at"));

        jdbc.update("update " + table + " set created_by = created_by"
            + (stamped ? ", updated_at = now() + interval '1 hour'" : "") + " where id = ?", id);

        assertThat(signals()).isEmpty();
    }

    // ---- every longer-lived state

    @ParameterizedTest(name = "{0}")
    @MethodSource("standingTables")
    void aLongerLivedStateSignalsWithoutADay(String table, String type) {
        planned(table);
        assertThat(signals()).as("new").contains(new Signal(type, null, null));

        forgetSignals();
        Column edited = columns(table).stream().filter(c -> !c.name().equals("created_by") && !c.name().equals("id")
            && !c.name().equals("updated_at") && !c.name().endsWith("_id")).findFirst().orElseThrow();
        jdbc.update("update " + table + " set " + edited.name() + " = " + edited.placeholder() + " where created_by = ?",
            edited.otherValue(), owner);
        assertThat(signals()).as("edited").contains(new Signal(type, null, null));

        forgetSignals();
        jdbc.update("delete from " + table + " where created_by = ?", owner);
        assertThat(signals()).as("deleted").contains(new Signal(type, null, null));
    }

    // ---- single cases

    @Test
    void whatTheAppWritesOnARecordIsSilent() {
        NOT_THE_OWNERS.forEach((table, prose) -> {
            UUID id = row(table);
            columns(table).stream().filter(c -> prose.contains(c.name())).forEach(column -> {
                forgetSignals();
                set(table, id, column, column.otherValue());
                assertThat(signals()).as(table + "." + column.name()).isEmpty();
            });
            assertThat(columns(table)).extracting(Column::name).containsAll(prose);
        });
    }

    @Test
    void recoveryThatStillLastsIsAnOpenRange() {
        UUID id = row("recovery_period");
        forgetSignals();

        jdbc.update("update recovery_period set ended_on = null where id = ?", id);

        assertThat(signals()).contains(new Signal("RECOVERY", DAY, null), new Signal("RECOVERY", DAY, DAY));
    }

    @Test
    void theReviewOfADecisionBelongsToTheDayOfTheReview() {
        UUID id = row("decision_entry");
        jdbc.update("update decision_entry set reviewed_at = null where id = ?", id);
        forgetSignals();

        jdbc.update("update decision_entry set reviewed_at = '2026-06-12T23:30:00+02:00' where id = ?", id);

        assertThat(signals()).contains(new Signal("DECISION", DAY, DAY),
            new Signal("DECISION", LocalDate.of(2026, 6, 12), LocalDate.of(2026, 6, 12)));
    }

    @Test
    void aWorkoutOfThePlanIsNotADaysWorkout() {
        UUID id = row("workout_session");
        jdbc.update("update workout_session set date = null where id = ?", id);
        forgetSignals();

        jdbc.update("update workout_session set created_at = now() - interval '1 day' where id = ?", id);

        assertThat(signals()).containsOnly(new Signal("standing.MESOCYCLE", null, null));
    }

    @Test
    void aSetWithoutItsWorkoutTakesTheDayFromTheExercise() {
        UUID exercise = row("exercise");
        withoutConstraints("exercise_set");
        UUID set = insert("exercise_set", Map.of("exercise_id", exercise));
        forgetSignals();

        jdbc.update("delete from exercise_set where id = ?", set);

        assertThat(signals()).containsExactly(new Signal("GYM", DAY, DAY));
    }

    @Test
    void anImportOfThirtyDaysNotesEachDayOnce() {
        for (int i = 0; i < 60; i++) {
            insert("water_log", Map.of("log_date", DAY.minusDays(i % 30)));
        }

        assertThat(jdbc.queryForObject("select count(*) from fact_change where created_by = ?", Integer.class, owner))
            .isEqualTo(30);
    }

    @Test
    void deletingAUserLeavesNothingBehind() {
        insert("water_log", Map.of("log_date", DAY));

        // The database deletes his logs itself, after the user is already gone.
        jdbc.update("delete from app_user where id = ?", owner);

        assertThat(signals()).isEmpty();
    }

    @Test
    void whatWasLoggedBeforeTheTableWasConnectedCountsAsKnown() {
        withoutConstraints("water_log");
        for (String at : List.of("2026-06-10T08:00:00Z", "2026-06-14T19:00:00Z")) {
            jdbc.update("update water_log set created_at = ?::timestamptz where id = ?", at,
                insert("water_log", Map.of("log_date", DAY)));
        }
        jdbc.update("update water_log set is_deleted = true where id = ?", insert("water_log",
            Map.of("log_date", DAY.minusDays(1))));
        for (String event : List.of("ins", "upd", "del")) {
            jdbc.execute("drop trigger trg_fact_change_water_" + event + " on water_log");
        }
        forgetSignals();

        jdbc.queryForList("select fact_change_attach('water_log', 'WATER', 'select r.log_date, r.log_date')");

        assertThat(jdbc.queryForList("select fact_type || ' ' || day_from || ' ' || (changed_at at time zone 'UTC')"
            + " || ' ' || (processed_at is not null) from fact_change where created_by = ?", String.class, owner))
            .containsExactly("WATER 2026-06-10 2026-06-14 19:00:00 true");
    }

    /** Not every table has a key to the user: one row left behind by a deleted user must not stop the new version. */
    @Test
    void aRowOfAUserWhoIsGoneDoesNotStopTheFill() {
        withoutConstraints("water_log");
        insert("water_log", Map.of("log_date", DAY));
        for (String event : List.of("ins", "upd", "del")) {
            jdbc.execute("drop trigger trg_fact_change_water_" + event + " on water_log");
        }
        jdbc.update("update water_log set created_by = ? where id = ?", UUID.randomUUID(),
            insert("water_log", Map.of("log_date", DAY.minusDays(1))));
        forgetSignals();

        jdbc.queryForList("select fact_change_attach('water_log', 'WATER', 'select r.log_date, r.log_date')");

        assertThat(jdbc.queryForList("select day_from from fact_change where fact_type = 'WATER' and created_by = ?",
            LocalDate.class, owner)).containsExactly(DAY);
    }

    @Test
    void theDayInTheDatabaseIsTheDayOfTheApp() {
        ZoneId app = ZoneId.of(zone.zone());
        for (String at : List.of("2026-01-15T22:30:00Z", "2026-01-15T23:30:00Z", "2026-06-15T21:30:00Z",
            "2026-06-15T22:30:00Z", "2026-10-25T00:30:00Z", "2026-03-28T23:30:00Z")) {
            assertThat(jdbc.queryForObject("select owner_day(?::timestamptz)", LocalDate.class, at)).as(at)
                .isEqualTo(Instant.parse(at).atZone(app).toLocalDate());
        }
    }

    // ---- rows made from the columns of a table

    record Column(String name, String type, boolean needed) {

        boolean isDay() {
            return type.equals("date") || type.startsWith("timestamp") && !name.equals("created_at")
                && !name.equals("updated_at");
        }

        String placeholder() {
            return "?::" + type;
        }

        Object value() {
            return isDay() ? valueOn(DAY) : sample(1);
        }

        Object otherValue() {
            return isDay() ? valueOn(LATER) : sample(2);
        }

        Object valueOn(LocalDate day) {
            return type.equals("date") ? day : OffsetDateTime.of(day, LocalTime.NOON, ZoneOffset.UTC);
        }

        private Object sample(int n) {
            return switch (type) {
                case "uuid" -> new UUID(0, n);
                case "boolean" -> n == 2;
                case "jsonb" -> "{\"n\": " + n + "}";
                case "time without time zone" -> "1" + n + ":00";
                case "timestamp with time zone", "timestamp without time zone" -> "2026-06-0" + n + "T10:00:00Z";
                default -> type.endsWith("[]") ? "{" + n + "}" : String.valueOf(n);
            };
        }
    }

    private List<Column> columns(String table) {
        return jdbc.query("""
            select a.attname, format_type(a.atttypid, null) as type,
                   a.attnotnull and not a.atthasdef and a.attidentity = '' as needed
              from pg_attribute a
             where a.attrelid = ?::regclass and a.attnum > 0 and not a.attisdropped and a.attgenerated = ''
             order by a.attnum
            """, (rs, i) -> new Column(rs.getString(1), rs.getString(2), rs.getBoolean(3)), table);
    }

    /** A row of the table on {@link #DAY}, with its parent when it hangs on one. */
    private UUID row(String table) {
        withoutConstraints(table);
        String parent = PARENT.get(table);
        if (parent == null) {
            return insert(table, Map.of());
        }
        return insert(table, Map.of(parent + "_id", row(parent)));
    }

    /** A row of a longer-lived state; an exercise is one when its workout has no day (the plan itself). */
    private void planned(String table) {
        String parent = PARENT.get(table);
        if (parent == null) {
            row(table);
            return;
        }
        UUID plan = row(parent);
        jdbc.update("update " + parent + " set date = null where id = ?", plan);
        withoutConstraints(table);
        forgetSignals();
        insert(table, Map.of(parent + "_id", plan));
    }

    private UUID insert(String table, Map<String, Object> given) {
        UUID id = UUID.randomUUID();
        Map<Column, Object> values = new LinkedHashMap<>();
        for (Column column : columns(table)) {
            if (column.name().equals("id")) {
                values.put(column, id);
            } else if (column.name().equals("created_by")) {
                values.put(column, owner);
            } else if (given.containsKey(column.name())) {
                values.put(column, given.get(column.name()));
            } else if (column.name().equals("is_deleted")) {
                values.put(column, false);
            } else if (column.needed() || column.isDay()) {
                values.put(column, column.value());
            }
        }
        jdbc.update("insert into " + table + " (" + values.keySet().stream().map(Column::name)
            .collect(Collectors.joining(", ")) + ") values (" + values.keySet().stream().map(Column::placeholder)
            .collect(Collectors.joining(", ")) + ")", values.values().toArray());
        return id;
    }

    /** Rolled back with the transaction: PostgreSQL changes a table transactionally. */
    private void withoutConstraints(String table) {
        List<String> drops = new ArrayList<>(jdbc.queryForList("select format('alter table %s drop constraint %I cascade',"
            + " conrelid::regclass, conname) from pg_constraint where conrelid = ?::regclass and contype in ('f', 'c')",
            String.class, table));
        drops.forEach(jdbc::execute);
    }

    private void set(String table, UUID id, Column column, Object value) {
        jdbc.update("update " + table + " set " + column.name() + " = " + column.placeholder() + " where id = ?", value, id);
    }

    private Signal signal(String table, String type, LocalDate day) {
        return UNDATED.contains(table) ? new Signal(type, null, null) : new Signal(type, day, day);
    }

    private Set<Signal> signals() {
        return Set.copyOf(jdbc.query("select distinct fact_type, day_from, day_to from fact_change"
            + " where created_by = ? and processed_at is null", (rs, i) -> new Signal(rs.getString(1),
            rs.getObject(2, LocalDate.class), rs.getObject(3, LocalDate.class)), owner));
    }

    private void forgetSignals() {
        jdbc.update("delete from fact_change where created_by = ?", owner);
    }
}
