package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.DayAdjustmentPopulator;
import io.mrkuhne.mezo.support.populator.ExerciseDiscomfortPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.SportSlotSkipPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WorkoutDayAdjustmentPopulator;
import io.mrkuhne.mezo.support.populator.WorkoutTimeOverridePopulator;
import jakarta.persistence.EntityManager;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

/**
 * Guard G7 of the common source (mezo-r36n9.585, spec §6): a table with a reader can still keep a column to itself. His
 * notes to an exercise were saved for months and no AI feature ever read them. Here every column of every fact table is
 * given another value, and the fact has to change with it; one that stays silent needs its reason in {@link #NOT_TOLD}.
 * A new column fails until the reader tells it or somebody writes down why not.
 */
@Transactional
@Import({FactSamples.class, WorkoutTimeOverridePopulator.class, DayAdjustmentPopulator.class, ExerciseDiscomfortPopulator.class})
class FactColumnsToldIT extends AbstractIntegrationTest {

    private static final Set<String> OF_EVERY_TABLE = Set.of("id", "created_by", "created_at", "updated_at", "is_deleted");

    private static final String BOOKKEEPING = "how the row got here or hangs together, nothing about him";
    private static final String WORKED_OUT = "the app worked it out from what is told anyway";
    private static final String OF_THE_PLAN = "what was planned; the fact says what was done";
    private static final String WATCH_DETAIL = "the fact tells the watch's few numbers that say something by themselves";
    private static final String READ_WITH_ANOTHER = "says how to read the value next to it, and is told with that";

    /** „table.column” → why the fact does not change with it. */
    private static final Map<String, String> NOT_TOLD = reasons(
        BOOKKEEPING, "meal.provenance meal.photo_id meal.client_ref meal_item.line_order meal_item.source"
            + " meal_item.recipe_id meal_item.pantry_item_id meal_item.snapshot_basis_unit meal_item.recipe_snapshot_name"
            + " water_log.client_ref supplement_intake.client_ref supplement_intake.slot_key weight_log.source"
            + " weight_log.external_id sleep_log.source"
            + " sleep_log.external_id sleep_log.source_app daytime_sleep.source_app daytime_sleep.typed check_in.state"
            + " check_in.saved_at check_in.asked_items check_in.adaptive_item check_in.adaptive_reason"
            + " check_in_snapshot.hr_at check_in_snapshot.hrv_at check_in_snapshot.source check_in_snapshot.computed_by"
            + " sport_session.client_ref exercise_set.set_index exercise_set.done_at exercise_set.client_ref"
            + " exercise_discomfort.source workout_session.mesocycle_id workout_session.origin"
            + " workout_session.finished_at workout_session.client_ref workout_session.workout_key"
            + " run_session_log.block_id run_session_log.week_number run_session_log.session_key"
            + " wearable_workout.external_id wearable_workout.source_name wearable_workout.source_bundle"
            + " calendar_event.external_id calendar_event.calendar_name calendar_event.recurring"
            + " calendar_event.availability journal_entry.source journal_entry.client_ref intention_focus.client_ref"
            + " decision_entry.review_due habit_day.source day_close.journal_entry_id day_close.client_ref"
            + " mention.source mention.source_ref_kind mention.source_ref_id recovery_period.last_check_date"
            + " recovery_period.shift_meso_id recovery_period.shift_days recovery_period.prev_start"
            + " recovery_period.prev_end recovery_period.prev_current_week recovery_period.prev_last_run"
            + " recovery_period.prev_sets planned_skip.day_of_week planned_skip.session_key sport_slot_skip.day_of_week"
            + " day_adjustment.bundle_id day_adjustment.proposal_id day_adjustment.client_ref",
        WORKED_OUT, "meal.breakdown planned_skip.planned_kcal check_in_snapshot.sleep_minutes"
            + " decision_entry.context_snapshot habit_day.xp_awarded needs_day.green_count"
            + " needs_day.all_green needs_day.xp_awarded needs_day.streak_days day_close.boop_line day_close.boop_line_hash"
            + " day_close.plan_goals mention.duration_s mention.tone mention.tied_to_kind mention.tied_to_label"
            + " mention.flagged mention.intensity mention.context_label workout_session.stars workout_session.verdict",
        OF_THE_PLAN, "meal.window_from meal.window_to exercise_set.target_weight_kg exercise_set.target_reps"
            + " exercise_set.target_rep_min exercise_set.target_rep_max exercise_set.technique workout_session.type"
            + " workout_session.muscle workout_session.muscle_accent workout_session.note workout_session.duration_est"
            + " workout_session.order_index workout_session.week_variant recovery_period.expected_end"
            + " recovery_period.comeback_waived recovery_day_release.lighten sport_schedule_slot.location"
            + " sport_schedule_slot.intensity_label",
        WATCH_DETAIL, "sleep_log.in_bed_min sleep_log.light_min sleep_log.source_quality_pct sleep_log.hypnogram"
            + " wearable_workout.max_hr daily_metric.min_hr daily_metric.basal_kcal",
        READ_WITH_ANOTHER, "sport_session.intensity sport_session.kcal_is_estimate run_session_log.kcal_is_estimate"
            + " exercise_set.side check_in.craving_kinds meal_item.recipe_overrides exercise_discomfort.catalog_id",
        "no screen and no job fills it", "run_session_log.sprint_landmark day_adjustment.reason",
        "the title says what it is; the rest is somebody else's data", "calendar_event.attendee_count"
            + " calendar_event.attendee_names calendar_event.organizer_is_me calendar_event.location calendar_event.notes");

    /** Columns that know only certain words. */
    private static final Map<String, List<String>> WORDS = Map.of(
        "intake_day_mark.status", List.of("COMPLETE", "INCOMPLETE"),
        "supplement_intake.slot_key", List.of("morning"),
        "check_in.craving_kinds", List.of("{EDES}", "[\"EDES\"]"),
        "planned_skip.kind", List.of("MEAL", "SPORT"),
        "planned_skip.reason_category", List.of("ILLNESS"),
        "recovery_period.category", List.of("TRAVEL"),
        "recovery_period.estimate", List.of("WEEK"),
        "readiness_choice.choice", List.of("KEEP"),
        "sport_schedule_slot.kind", List.of("match"));

    @Autowired private JdbcTemplate jdbc;
    @Autowired private EntityManager em;
    @Autowired private FactSamples samples;
    @Autowired private List<FactReader> readers;
    @Autowired private TrainPopulator train;
    @Autowired private ExerciseDiscomfortPopulator discomforts;
    @Autowired private SportSlotSkipPopulator slotSkips;
    @Autowired private WorkoutTimeOverridePopulator timeOverrides;
    @Autowired private IntentionPopulator intentions;
    @Autowired private DayAdjustmentPopulator dayAdjustments;
    @Autowired private WorkoutDayAdjustmentPopulator workoutDayAdjustments;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);

    record Column(String name, String type) {}

    @ParameterizedTest(name = "{0}")
    @EnumSource(FactType.class)
    void everyColumnIsToldOrHasItsReason(FactType type) {
        UUID owner = samples.owner();
        samples.facts(today).get(type).accept(owner);
        more(type, owner);
        em.flush();

        Set<String> silent = new TreeSet<>();
        for (String table : type.tables()) {
            assertThat(jdbc.queryForObject("select count(*) from " + table + " where created_by = ?", Integer.class, owner))
                .as("an example row of " + table).isPositive();
            withoutConstraints(table);
            columns(table).stream().filter(c -> !OF_EVERY_TABLE.contains(c.name()) && !isTold(type, owner, table, c))
                .forEach(c -> silent.add(table + "." + c.name()));
        }

        assertThat(silent).as("columns no AI feature hears of: tell them in the reader, or say here why not")
            .isEqualTo(new TreeSet<>(NOT_TOLD.keySet().stream()
                .filter(name -> type.tables().contains(name.substring(0, name.indexOf('.')))).toList()));
    }

    @Test
    void theListNamesOnlyTablesOfAFact() {
        Set<String> tables = new TreeSet<>();
        Arrays.stream(FactType.values()).forEach(type -> tables.addAll(type.tables()));

        assertThat(NOT_TOLD.keySet()).allSatisfy(name -> assertThat(tables).contains(name.substring(0, name.indexOf('.'))));
    }

    /** The samples have one row of the kind; these are the kind's other tables. */
    private void more(FactType type, UUID owner) {
        int dow = today.getDayOfWeek().getValue() - 1;
        switch (type) {
            case CHECK_IN -> jdbc.update("insert into check_in_snapshot (id, created_by, check_in_id, hr_bpm, hrv_ms,"
                + " hrv_usual_ms, steps, steps_is_day_total, sleep_minutes, computed_by, updated_at) select"
                + " gen_random_uuid(), created_by, id, 61, 44, 50, 5200, false, 410, 'server', now() from check_in"
                + " where created_by = ?", owner);
            case GYM -> {
                discomforts.discomfort(owner, today, "n:Vállnyomás");
                ExerciseEntity bench = em.createQuery("from ExerciseEntity where createdBy = :o", ExerciseEntity.class)
                    .setParameter("o", owner).getSingleResult();
                train.createFeedback(owner, jdbc.queryForObject("select id from workout_session where date is not null"
                    + " and created_by = ?", UUID.class, owner), bench.getId(), 3, 3, 2);
            }
            case PLANNED_SESSION -> {
                UUID block = train.createActiveMeso(owner).getId();
                for (int day : List.of(dow, (dow + 1) % 7)) { // today moved by an override, tomorrow by the timetable
                    train.createExercise(owner, train.createTemplateDay(owner, block,
                        List.of("Hét", "Ked", "Sze", "Csü", "Pén", "Szo", "Vas").get(day)).getId(), "Fekvenyomás", 0);
                    train.createGymSlot(owner, day, "18:15");
                }
                timeOverrides.createOverride(owner, today, LocalTime.of(17, 0));
            }
            case SKIP -> slotSkips.createSkip(owner, dow, "19:30", today);
            case INTENTION -> intentions.reflection(owner, today, "yes");
            case DAY_ADJUSTMENT -> {
                dayAdjustments.adjustment(owner, today, "SHORTEN_SESSION", "active",
                    Map.of("date", today.toString(), "minutes", 40));
                workoutDayAdjustments.createAdjustment(owner, today, (short) -1);
            }
            default -> { }
        }
    }

    private boolean isTold(FactType type, UUID owner, String table, Column column) {
        List<LifeFact> before = read(type, owner);
        for (String value : values(table, column)) {
            jdbc.execute("savepoint one_column");
            try {
                jdbc.update("update " + table + " set " + column.name() + " = ?::" + column.type()
                    + " where created_by = ?", value, owner);
                if (!read(type, owner).equals(before)) {
                    return true;
                }
            } catch (RuntimeException notAValueOfThisColumn) {
                // the next one may be
            } finally {
                em.clear();
                jdbc.execute("rollback to savepoint one_column");
            }
        }
        return false;
    }

    private List<LifeFact> read(FactType type, UUID owner) {
        em.clear();
        return readers.stream().filter(r -> r.type() == type).findFirst().orElseThrow()
            .read(owner, today.minusDays(3), today.plusDays(3));
    }

    private List<String> values(String table, Column column) {
        List<String> values = new ArrayList<>(WORDS.getOrDefault(table + "." + column.name(), switch (column.type()) {
            case "boolean" -> List.of("true", "false");
            case "uuid" -> List.of(new UUID(0, 7).toString());
            case "jsonb" -> List.of("[]", "{}", "[\"x\"]", "{\"x\": 1}");
            case "date" -> List.of(today.minusDays(2).toString());
            case "time without time zone" -> List.of("03:33");
            case "timestamp with time zone", "timestamp without time zone" -> List.of(today + "T03:33:00Z");
            default -> column.type().endsWith("[]") ? List.of("{1}", "{x}") : List.of("2", "3", "3600", "03:33");
        }));
        values.add(null);
        return values;
    }

    private void withoutConstraints(String table) {
        jdbc.queryForList("select format('alter table %s drop constraint %I cascade', conrelid::regclass, conname)"
            + " from pg_constraint where conrelid = ?::regclass and contype in ('f', 'c')", String.class, table)
            .forEach(jdbc::execute);
    }

    private List<Column> columns(String table) {
        return jdbc.query("select a.attname, format_type(a.atttypid, null) from pg_attribute a where a.attrelid ="
            + " ?::regclass and a.attnum > 0 and not a.attisdropped and a.attgenerated = '' order by a.attnum",
            (rs, i) -> new Column(rs.getString(1), rs.getString(2)), table);
    }

    private static Map<String, String> reasons(String... reasonThenColumns) {
        Map<String, String> reasons = new TreeMap<>();
        for (int i = 0; i < reasonThenColumns.length; i += 2) {
            for (String column : reasonThenColumns[i + 1].split(" ")) {
                assertThat(reasons.put(column, reasonThenColumns[i])).as(column + " stands here twice").isNull();
            }
        }
        return reasons;
    }
}
