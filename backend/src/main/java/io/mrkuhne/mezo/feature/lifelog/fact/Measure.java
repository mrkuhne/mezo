package io.mrkuhne.mezo.feature.lifelog.fact;

/**
 * Every number a logged fact can carry (mezo-r36n9.585, spec §5.1). The metric series are built from these, so a new
 * number on a fact needs a constant here and nothing else.
 *
 * <p>A {@link #derived()} measure is worked out by the app and may change without anything being logged (a meal's
 * score, an estimated kcal that follows the body weight): it reaches the context and the series, never the
 * fingerprint, so a recalculation alone rewrites no text.
 */
public enum Measure {
    KCAL("kcal"),
    KCAL_ESTIMATE("kcal", true),
    PROTEIN_G("g"),
    CARBS_G("g"),
    FAT_G("g"),
    FIBER_G("g"),
    SUGAR_G("g"),
    SALT_G("g"),
    /** kcal of the lines that carry a NOVA class at all. */
    NOVA_KNOWN_KCAL("kcal"),
    NOVA4_KCAL("kcal"),
    MEAL_SCORE("pont", true),
    WATER_ML("ml"),
    DOSE("adag"),
    CYCLE_DAY("nap", true),
    WEIGHT_KG("kg"),
    SLEEP_H("óra"),
    SLEEP_QUALITY("/10"),
    AWAKENINGS("ébredés"),
    /** Clock hours: 23:30 is 23.5; a bedtime after midnight runs on (00:30 is 24.5), so the evening stays one scale. */
    CLOCK_HOUR("óra"),
    BEDTIME_HOUR("óra"),
    WAKEUP_HOUR("óra"),
    ENERGY("/10"),
    MOOD("/10"),
    STRESS("/10"),
    BODY("/10"),
    MENTAL("/10"),
    RESTED("/10"),
    SORENESS("/10"),
    /** 0 when the owner said nothing hurts. */
    PAIN("/10"),
    MOTIVATION("/10"),
    HUNGER("/10"),
    CRAVING("/10"),
    DIGESTION("/10"),
    CONNECTION("/10"),
    DAY_RATING("/5"),
    DURATION_MIN("perc"),
    RPE("/10"),
    SHOULDER_STRAIN("/10"),
    VOLUME_KG("kg"),
    SETS("sorozat"),
    WORKLOAD(""),
    JOINT_PAIN(""),
    HR_RECOVERY_S("mp"),
    ROUNDS("kör"),
    DISTANCE_M("m"),
    AVG_HR("ütés/perc"),
    STEPS("lépés"),
    RESTING_HR("ütés/perc"),
    ACTIVE_KCAL("kcal"),
    EXERCISE_MIN("perc"),
    HRV_MS("ms"),
    ALCOHOL("ital"),
    CAFFEINE("adag"),
    /** 1 = done, 0 = not done, for a yes-or-no fact. */
    DONE(""),
    XP("XP", true),
    /** One per fact, for the series that count facts. */
    COUNT("db"),
    NEED_LEVEL("%"),
    OUTCOME("/5");

    private final String unit;
    private final boolean derived;

    Measure(String unit) {
        this(unit, false);
    }

    Measure(String unit, boolean derived) {
        this.unit = unit;
        this.derived = derived;
    }

    public String unit() {
        return unit;
    }

    public boolean derived() {
        return derived;
    }
}
