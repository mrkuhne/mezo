package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import java.math.BigDecimal;

/**
 * mezo-r36n9.457: pure check that a model-proposed weekly threshold is a real, open claim — a known metric with a
 * last-week value, {@code lt|gt}, inside the metric's plausible band and near enough to last week that the outcome is
 * genuinely uncertain. Anything else is dropped before it is stored.
 */
public final class WeeklyPredictionGuard {

    private WeeklyPredictionGuard() {
    }

    /** Plausible band (workouts: distinct done days, at most 7) and the farthest a threshold may sit from last week's value, per metric. */
    private record Bounds(BigDecimal min, BigDecimal max, BigDecimal open) {
    }

    private static Bounds bounds(String metric, BigDecimal baseline) {
        return switch (metric) {
            case PredictionEntity.METRIC_SLEEP_AVG -> new Bounds(new BigDecimal("3"), new BigDecimal("11"), new BigDecimal("1.5"));
            case PredictionEntity.METRIC_TRAINING_VOLUME -> new Bounds(BigDecimal.ZERO, new BigDecimal("7"), new BigDecimal("3"));
            case PredictionEntity.METRIC_WEIGHT_TREND -> new Bounds(baseline.subtract(new BigDecimal("5")),
                    baseline.add(new BigDecimal("5")), new BigDecimal("2"));
            default -> null;
        };
    }

    public static boolean accept(String metricKey, String targetOp, BigDecimal targetValue, BigDecimal baseline) {
        if (metricKey == null || targetValue == null || baseline == null
                || !(PredictionEntity.OP_LT.equals(targetOp) || PredictionEntity.OP_GT.equals(targetOp))) {
            return false;
        }
        Bounds b = bounds(metricKey, baseline);
        if (b == null || targetValue.compareTo(b.min()) < 0 || targetValue.compareTo(b.max()) > 0) {
            return false;
        }
        // a threshold on the band's edge can never come true (strict comparison): „gt 7 edzés”, „lt 0 edzés”
        if (PredictionEntity.OP_GT.equals(targetOp) ? targetValue.compareTo(b.max()) >= 0 : targetValue.compareTo(b.min()) <= 0) {
            return false;
        }
        return targetValue.subtract(baseline).abs().compareTo(b.open()) <= 0;
    }
}
