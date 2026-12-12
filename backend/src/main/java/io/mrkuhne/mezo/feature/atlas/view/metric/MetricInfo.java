package io.mrkuhne.mezo.feature.atlas.view.metric;

import io.mrkuhne.mezo.feature.companion.service.MetricKey;

/** What Atlas knows about one askable metric besides its series: unit, English label, data-use domain, display form. */
public record MetricInfo(MetricKey key, String unit, String labelEn, String domain, Form form, boolean higherIsBetter) {

    /** How a value is written for the owner. */
    public enum Form {
        /** One decimal below 100, none from there. */
        NUMBER,
        /** Whole numbers only (counts, steps). */
        COUNT,
        /** Hours as "7 ó 12 p" / "7 h 12 min". */
        DURATION_HOURS,
        /** Hour of day as HH:mm; values past 24 wrap (a bedtime after midnight). */
        CLOCK
    }

    public String label(String language) {
        return "en".equals(language) ? labelEn : key.labelHu();
    }
}
