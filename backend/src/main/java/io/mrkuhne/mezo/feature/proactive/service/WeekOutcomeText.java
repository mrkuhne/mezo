package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import java.math.BigDecimal;
import java.math.RoundingMode;

/**
 * mezo-r36n9.457: the closed week's value in his words — „7,1 óra lett”, „5 edzés lett”, „82,1 kg lett” (Hungarian
 * decimal comma, one decimal for averages, whole workouts).
 */
public final class WeekOutcomeText {

    /** The actual text of a weekly prediction closed without enough data. */
    public static final String NOT_ENOUGH_DATA = "nem volt elég adat";

    private WeekOutcomeText() {
    }

    public static String of(String metricKey, BigDecimal value) {
        return switch (metricKey) {
            case PredictionEntity.METRIC_TRAINING_VOLUME -> value.setScale(0, RoundingMode.HALF_UP).toPlainString() + " edzés lett";
            case PredictionEntity.METRIC_SLEEP_AVG -> oneDecimal(value) + " óra lett";
            default -> oneDecimal(value) + " kg lett";
        };
    }

    private static String oneDecimal(BigDecimal v) {
        return v.setScale(1, RoundingMode.HALF_UP).toPlainString().replace('.', ',');
    }
}
