package io.mrkuhne.mezo.feature.lifelog.fact;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * Every kind of thing the owner logs, plans or leaves out on a day (mezo-r36n9.585, spec §5.1). One constant per kind:
 * its Hungarian name, who may read it, and the tables it lives in. A constant needs one {@code FactReader}; a new
 * owned table needs a constant or another class in {@code TableRegistryTest}. Both are checked by the build.
 *
 * <p>The first table is the one {@code LifeFact.sourceId} points into (the learning pause marks rows by it).
 */
public enum FactType {
    MEAL("étkezés", "meal", "meal_item"),
    /** Whether the day's food log is complete, in the owner's own judgement. */
    INTAKE_MARK("étkezési napló jelölése", "intake_day_mark"),
    WATER("víz", "water_log"),
    SUPPLEMENT("étrend-kiegészítő", "supplement_intake"),
    MEDICATION("gyógyszeradag", "medication_dose"),
    WEIGHT("súlymérés", "weight_log"),
    SLEEP("alvás", "sleep_log"),
    DAYTIME_SLEEP("nappali alvás", "daytime_sleep"),
    CHECK_IN("bejelentkezés", Privacy.NORMAL, Privacy.INTIMATE, "check_in", "check_in_snapshot"),
    SPORT("mozgás", "sport_session"),
    GYM("edzés", "workout_session", "exercise_set", "exercise_feedback", "exercise_discomfort"),
    RUN("futás", "run_session_log"),
    WATCH_WORKOUT("óra által mért mozgás", "wearable_workout"),
    DAILY_METRIC("napi óraadat", "daily_metric"),
    CALENDAR_EVENT("naptári esemény", "calendar_event"),
    SPORT_EVENT("egyszeri sportesemény", "sport_event"),
    PLANNED_SESSION("tervezett edzés", "gym_schedule_slot", "sport_schedule_slot", "workout_time_override"),
    SKIP("kihagyás", "planned_skip", "sport_slot_skip"),
    RECOVERY("kímélő mód", "recovery_period", "recovery_day_release"),
    JOURNAL("naplóbejegyzés", Privacy.INTIMATE, Privacy.INTIMATE, "journal_entry"),
    GRATITUDE("hála", Privacy.INTIMATE, Privacy.INTIMATE, "gratitude_entry"),
    DECISION("döntés", Privacy.INTIMATE, Privacy.INTIMATE, "decision_entry"),
    INTENTION("napi szándék", "intention_focus", "daily_intention"),
    HABIT("szokás", "habit_day"),
    RITUAL("esti rituálé", Privacy.NORMAL, Privacy.INTIMATE, "ritual_day"),
    DAY_CLOSE("napzárás", "day_close"),
    DAY_MARKER("napi jelölő", "day_marker"),
    NEEDS("életjelek", Privacy.INTIMATE, Privacy.INTIMATE, "needs_day"),
    MENTION("említés", Privacy.NORMAL, Privacy.INTIMATE, "mention"),
    EXPERIMENT_DAY("kísérlet napja", "experiment_day"),
    DAY_ADJUSTMENT("a nap módosítása", "day_adjustment", "workout_day_adjustment", "readiness_choice");

    private final String label;
    private final Privacy privacy;
    private final Privacy notePrivacy;
    private final Set<String> tables;

    FactType(String label, String... tables) {
        this(label, Privacy.NORMAL, Privacy.NORMAL, tables);
    }

    FactType(String label, Privacy privacy, Privacy notePrivacy, String... tables) {
        this.label = label;
        this.privacy = privacy;
        this.notePrivacy = notePrivacy;
        this.tables = java.util.Collections.unmodifiableSet(new LinkedHashSet<>(List.of(tables)));
    }

    /** The Hungarian name, singular: „+3 étkezés”. */
    public String label() {
        return label;
    }

    public Privacy privacy() {
        return privacy;
    }

    /** Who may read the owner's own words on the fact; the numbers beside them may be less personal. */
    public Privacy notePrivacy() {
        return notePrivacy;
    }

    public Set<String> tables() {
        return tables;
    }

    /** The table {@code LifeFact.sourceId} is a row of. */
    public String sourceTable() {
        return tables.iterator().next();
    }
}
