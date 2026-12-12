package io.mrkuhne.mezo.feature.atlas.view.metric;

import io.mrkuhne.mezo.feature.atlas.view.metric.MetricInfo.Form;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;

/**
 * The metrics Atlas may show: every {@link MetricKey} that is a real per-day reading (the calendar flag WEEKEND and
 * the internal TEXT_SOCIAL_CONTACT are not askable). One place for unit, English label and data-use domain.
 */
public final class MetricInfos {

    private static final Map<MetricKey, MetricInfo> ALL = new LinkedHashMap<>();

    static {
        // sleep
        add(MetricKey.SLEEP_QUALITY, "/10", "sleep quality", "sleep", Form.NUMBER, true);
        add(MetricKey.SLEEP_DURATION_H, "", "sleep duration", "sleep", Form.DURATION_HOURS, true);
        add(MetricKey.BEDTIME_HOUR, "", "bedtime", "sleep", Form.CLOCK, false);
        add(MetricKey.WAKEUP_HOUR, "", "wake-up time", "sleep", Form.CLOCK, false);
        add(MetricKey.SLEEP_AWAKENINGS, "", "night awakenings", "sleep", Form.COUNT, false);
        add(MetricKey.BEDTIME_VARIABILITY, "h", "bedtime variability", "sleep", Form.NUMBER, false);
        add(MetricKey.CHECKIN_RESTED, "/10", "rested", "sleep", Form.NUMBER, true);
        // training
        add(MetricKey.TRAINING_RPE, "/10", "training RPE", "training", Form.NUMBER, false);
        add(MetricKey.SPORT_LOAD_MIN, "min", "sport load", "training", Form.COUNT, false);
        add(MetricKey.GYM_VOLUME_KG, "kg", "gym volume", "training", Form.COUNT, false);
        add(MetricKey.GYM_WORKLOAD, "/10", "gym felt workload", "training", Form.NUMBER, false);
        add(MetricKey.RUN_HR_RECOVERY_S, "s", "heart-rate recovery", "training", Form.COUNT, true);
        add(MetricKey.ACWR, "", "acute:chronic load", "training", Form.NUMBER, false);
        add(MetricKey.TRAINING_MONOTONY, "", "training monotony", "training", Form.NUMBER, false);
        add(MetricKey.COMBINED_LOAD_MIN, "min", "combined load", "training", Form.COUNT, false);
        add(MetricKey.STEPS, "", "steps", "training", Form.COUNT, true);
        add(MetricKey.ACTIVE_KCAL, "kcal", "active energy", "training", Form.COUNT, true);
        add(MetricKey.EXERCISE_MIN, "min", "exercise minutes", "training", Form.COUNT, true);
        // recovery
        add(MetricKey.GYM_JOINT_PAIN, "/10", "joint pain", "recovery", Form.NUMBER, false);
        add(MetricKey.SHOULDER_STRAIN, "/10", "shoulder strain", "recovery", Form.NUMBER, false);
        add(MetricKey.CHECKIN_SORENESS, "/10", "muscle soreness", "recovery", Form.NUMBER, false);
        add(MetricKey.CHECKIN_PAIN, "/10", "pain (daily peak)", "recovery", Form.NUMBER, false);
        add(MetricKey.RESTING_HR, "bpm", "resting heart rate", "recovery", Form.COUNT, false);
        add(MetricKey.HRV_MS, "ms", "heart-rate variability", "recovery", Form.NUMBER, true);
        // nutrition
        add(MetricKey.LATE_MEAL_HOUR, "", "last meal time", "nutrition", Form.CLOCK, false);
        add(MetricKey.DAILY_KCAL, "kcal", "daily calories", "nutrition", Form.COUNT, false);
        add(MetricKey.DAILY_WATER_ML, "ml", "water intake", "nutrition", Form.COUNT, true);
        add(MetricKey.DAILY_PROTEIN_G, "g", "daily protein", "nutrition", Form.COUNT, true);
        add(MetricKey.DAILY_CARBS_G, "g", "daily carbohydrate", "nutrition", Form.COUNT, false);
        add(MetricKey.DAILY_FAT_G, "g", "daily fat", "nutrition", Form.COUNT, false);
        add(MetricKey.DAILY_SUGAR_G, "g", "daily sugar", "nutrition", Form.NUMBER, false);
        add(MetricKey.DAILY_SALT_G, "g", "daily salt", "nutrition", Form.NUMBER, false);
        add(MetricKey.DAILY_FIBER_G, "g", "daily fibre", "nutrition", Form.NUMBER, true);
        add(MetricKey.MEAL_SCORE, "/10", "meal score", "nutrition", Form.NUMBER, true);
        add(MetricKey.NOVA4_KCAL_PCT, "%", "ultra-processed share", "nutrition", Form.NUMBER, false);
        add(MetricKey.CHECKIN_HUNGER, "/10", "hunger", "nutrition", Form.NUMBER, false);
        add(MetricKey.CHECKIN_CRAVING, "/10", "cravings", "nutrition", Form.NUMBER, false);
        add(MetricKey.CHECKIN_DIGESTION, "/10", "digestion", "nutrition", Form.NUMBER, true);
        // body
        add(MetricKey.WEIGHT_DELTA_KG, "kg", "morning weight change", "body", Form.NUMBER, false);
        add(MetricKey.WEIGHT_TREND_PCT_WK, "%/wk", "weight trend", "body", Form.NUMBER, false);
        add(MetricKey.CHECKIN_BODY, "/10", "body feeling", "body", Form.NUMBER, true);
        add(MetricKey.MEDICATION_CYCLE_DAY, "", "medication cycle day", "body", Form.COUNT, false);
        add(MetricKey.MEDICATION_DOSE_MG, "mg", "medication dose", "body", Form.NUMBER, false);
        // mood
        add(MetricKey.CHECKIN_STRESS, "/10", "stress", "mood", Form.NUMBER, false);
        add(MetricKey.CHECKIN_ENERGY, "/10", "energy", "mood", Form.NUMBER, true);
        add(MetricKey.CHECKIN_MENTAL, "/10", "mental state", "mood", Form.NUMBER, true);
        add(MetricKey.CHECKIN_MOOD, "/10", "mood", "mood", Form.NUMBER, true);
        add(MetricKey.CHECKIN_MOTIVATION, "/10", "motivation", "mood", Form.NUMBER, true);
        add(MetricKey.CHECKIN_CONNECTION, "/10", "connection", "mood", Form.NUMBER, true);
        add(MetricKey.CHECKIN_DAY, "/10", "day rating", "mood", Form.NUMBER, true);
        add(MetricKey.DAY_SCORE, "", "day score", "mood", Form.NUMBER, true);
        add(MetricKey.DAY_CAPACITY_LOAD, "", "day load", "mood", Form.NUMBER, false);
        // habits
        add(MetricKey.HABITS_DONE, "", "habits done", "habits", Form.COUNT, true);
        add(MetricKey.RITUAL_CLOSED, "", "evening close done", "habits", Form.COUNT, true);
        add(MetricKey.DAILY_XP, "XP", "daily XP", "habits", Form.COUNT, true);
        // journal (text signals read from the journal)
        add(MetricKey.TEXT_MOOD, "", "mood (journal text)", "journal", Form.NUMBER, true);
        add(MetricKey.TEXT_ENERGY, "", "energy (journal text)", "journal", Form.NUMBER, true);
        add(MetricKey.TEXT_STRESS, "", "tension (journal text)", "journal", Form.NUMBER, false);
        // people
        add(MetricKey.SOCIAL_MENTIONS, "", "social mentions", "people", Form.COUNT, true);
    }

    private MetricInfos() {
    }

    private static void add(MetricKey key, String unit, String en, String domain, Form form, boolean better) {
        ALL.put(key, new MetricInfo(key, unit, en, domain, form, better));
    }

    public static Optional<MetricInfo> of(MetricKey key) {
        return Optional.ofNullable(ALL.get(key));
    }

    /** A name as the model or a client writes it: the enum name, any case, dashes allowed. */
    public static Optional<MetricInfo> parse(String name) {
        if (name == null || name.isBlank()) {
            return Optional.empty();
        }
        try {
            return of(MetricKey.valueOf(name.strip().toUpperCase(java.util.Locale.ROOT).replace('-', '_')));
        } catch (IllegalArgumentException e) {
            return Optional.empty();
        }
    }

    public static java.util.Collection<MetricInfo> all() {
        return ALL.values();
    }
}
