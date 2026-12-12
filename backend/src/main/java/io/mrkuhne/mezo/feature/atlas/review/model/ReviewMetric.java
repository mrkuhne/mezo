package io.mrkuhne.mezo.feature.atlas.review.model;

import io.mrkuhne.mezo.feature.companion.service.MetricKey;

/**
 * The measured areas a review can tell about. Each reads one per-day series and belongs to one data-use domain of
 * {@code AtlasDataUseService}. {@code higherIsBetter} is null where "more" is not "better" (load, energy intake): such
 * a metric is described, never ranked as a weakness.
 */
public enum ReviewMetric {

    SLEEP(MetricKey.SLEEP_DURATION_H, "sleep", "h", 1, Boolean.TRUE, "alvás", "sleep"),
    RESTING_HR(MetricKey.RESTING_HR, "recovery", "bpm", 0, Boolean.FALSE, "nyugalmi pulzus", "resting heart rate"),
    HRV(MetricKey.HRV_MS, "recovery", "ms", 0, Boolean.TRUE, "szívritmus-változékonyság", "heart rate variability"),
    LOAD(MetricKey.COMBINED_LOAD_MIN, "training", "min", 0, null, "napi terhelés", "daily training load"),
    KCAL(MetricKey.DAILY_KCAL, "nutrition", "kcal", 0, null, "napi energiabevitel", "daily energy intake"),
    MOOD(MetricKey.CHECKIN_MOOD, "mood", "", 1, Boolean.TRUE, "hangulat", "mood"),
    ENERGY(MetricKey.CHECKIN_ENERGY, "mood", "", 1, Boolean.TRUE, "energia", "energy");

    private final MetricKey key;
    private final String domain;
    private final String unit;
    private final int decimals;
    private final Boolean higherIsBetter;
    private final String labelHu;
    private final String labelEn;

    ReviewMetric(MetricKey key, String domain, String unit, int decimals, Boolean higherIsBetter, String labelHu, String labelEn) {
        this.key = key;
        this.domain = domain;
        this.unit = unit;
        this.decimals = decimals;
        this.higherIsBetter = higherIsBetter;
        this.labelHu = labelHu;
        this.labelEn = labelEn;
    }

    public MetricKey key() {
        return key;
    }

    public String domain() {
        return domain;
    }

    public String unit() {
        return unit;
    }

    public int decimals() {
        return decimals;
    }

    public Boolean higherIsBetter() {
        return higherIsBetter;
    }

    public String label(String language) {
        return "en".equals(language) ? labelEn : labelHu;
    }
}
