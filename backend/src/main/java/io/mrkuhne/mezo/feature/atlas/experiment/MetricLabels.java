package io.mrkuhne.mezo.feature.atlas.experiment;

import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import java.util.Arrays;
import java.util.EnumMap;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;

/**
 * Owner-visible metric names in his language, and the lookup of a metric by its wire key. Hungarian comes from
 * {@link MetricKey#labelHu()}; English has a short table, a key not in it is shown as its humanised wire key.
 */
public final class MetricLabels {

    private static final Map<MetricKey, String> EN = new EnumMap<>(MetricKey.class);

    static {
        EN.put(MetricKey.SLEEP_QUALITY, "sleep quality");
        EN.put(MetricKey.SLEEP_DURATION_H, "sleep duration");
        EN.put(MetricKey.TRAINING_RPE, "training effort (RPE)");
        EN.put(MetricKey.SPORT_LOAD_MIN, "sport load");
        EN.put(MetricKey.GYM_VOLUME_KG, "gym volume");
        EN.put(MetricKey.LATE_MEAL_HOUR, "time of the last meal");
        EN.put(MetricKey.DAILY_KCAL, "daily energy intake");
        EN.put(MetricKey.DAILY_WATER_ML, "water intake");
        EN.put(MetricKey.WEIGHT_DELTA_KG, "morning weight change");
        EN.put(MetricKey.CHECKIN_STRESS, "stress level");
        EN.put(MetricKey.CHECKIN_ENERGY, "energy level");
        EN.put(MetricKey.CHECKIN_BODY, "body feeling");
        EN.put(MetricKey.CHECKIN_MENTAL, "mental state");
        EN.put(MetricKey.BEDTIME_HOUR, "bedtime");
        EN.put(MetricKey.WAKEUP_HOUR, "wake-up time");
        EN.put(MetricKey.SLEEP_AWAKENINGS, "night awakenings");
        EN.put(MetricKey.DAILY_PROTEIN_G, "daily protein");
        EN.put(MetricKey.MEAL_SCORE, "meal score");
        EN.put(MetricKey.HABITS_DONE, "habits done");
        EN.put(MetricKey.RITUAL_CLOSED, "evening wind-down");
        EN.put(MetricKey.DAILY_XP, "daily XP");
        EN.put(MetricKey.WEEKEND, "weekend");
        EN.put(MetricKey.ACWR, "acute to chronic load");
        EN.put(MetricKey.COMBINED_LOAD_MIN, "combined training load");
        EN.put(MetricKey.DAILY_CARBS_G, "daily carbohydrate");
        EN.put(MetricKey.DAILY_FAT_G, "daily fat");
        EN.put(MetricKey.DAILY_SUGAR_G, "daily sugar");
        EN.put(MetricKey.DAILY_FIBER_G, "daily fibre");
        EN.put(MetricKey.CHECKIN_MOOD, "mood");
        EN.put(MetricKey.CHECKIN_RESTED, "feeling rested");
        EN.put(MetricKey.CHECKIN_SORENESS, "muscle soreness");
        EN.put(MetricKey.CHECKIN_PAIN, "pain (daily peak)");
        EN.put(MetricKey.CHECKIN_MOTIVATION, "motivation");
        EN.put(MetricKey.CHECKIN_HUNGER, "hunger");
        EN.put(MetricKey.CHECKIN_CRAVING, "cravings");
        EN.put(MetricKey.CHECKIN_DIGESTION, "digestion");
        EN.put(MetricKey.CHECKIN_DAY, "how the day went");
        EN.put(MetricKey.DAY_SCORE, "daily score");
        EN.put(MetricKey.STEPS, "steps");
        EN.put(MetricKey.RESTING_HR, "resting heart rate");
        EN.put(MetricKey.ACTIVE_KCAL, "active energy");
        EN.put(MetricKey.EXERCISE_MIN, "exercise minutes");
        EN.put(MetricKey.HRV_MS, "heart rate variability");
        EN.put(MetricKey.DAY_CAPACITY_LOAD, "how full the day is");
    }

    private MetricLabels() {
    }

    /** The label of the metric in {@code language} ({@code hu} or {@code en}). */
    public static String of(MetricKey key, String language) {
        if (!"en".equals(language)) {
            return key.labelHu();
        }
        String en = EN.get(key);
        return en != null ? en : key.wireKey().replace('-', ' ');
    }

    /** The metric whose wire key (kebab-case, as in the pair catalog) or enum name is {@code raw}; empty when none. */
    public static Optional<MetricKey> parse(String raw) {
        if (raw == null || raw.isBlank()) {
            return Optional.empty();
        }
        String normalised = raw.strip().toLowerCase(Locale.ROOT).replace('_', '-');
        return Arrays.stream(MetricKey.values()).filter(k -> k.wireKey().equals(normalised)).findFirst();
    }
}
