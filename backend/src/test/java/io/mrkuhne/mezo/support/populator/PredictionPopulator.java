package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** Test data factory for {@code prediction} rows (proactive P1). */
@TestComponent
@RequiredArgsConstructor
public class PredictionPopulator {

    private final PredictionRepository predictionRepository;

    public PredictionEntity prediction(UUID createdBy, LocalDate weekStart, String metricKey,
                                       String expectedDirection, String status) {
        PredictionEntity entity = new PredictionEntity();
        entity.setCreatedBy(createdBy);
        entity.setWeekStart(weekStart);
        entity.setTitle("Teszt predikció");
        entity.setBasis("Teszt alap.");
        entity.setConfidence(null);
        entity.setMetricKey(metricKey);
        entity.setExpectedDirection(expectedDirection);
        entity.setValidFrom(weekStart);
        entity.setValidTo(weekStart.plusDays(6));
        entity.setStatus(status);
        entity.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return predictionRepository.saveAndFlush(entity);
    }

    /**
     * A Szakértők expert prediction (mezo-r36n9.362 S3): the daily mean of {@code metricKey} on {@code day} must be
     * below ({@code lt}) / above ({@code gt}) {@code target}. Pending, generated now.
     */
    public PredictionEntity expert(UUID createdBy, String expertKey, String metricKey, String op, String target,
                                   LocalDate day) {
        PredictionEntity entity = new PredictionEntity();
        entity.setCreatedBy(createdBy);
        entity.setExpertKey(expertKey);
        entity.setWeekStart(day.with(java.time.temporal.TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY)));
        entity.setTitle("Holnap kevesebbet alszol.");
        entity.setBasis("Holnap kevesebbet alszol.");
        entity.setMetricKey(metricKey);
        entity.setTargetOp(op);
        entity.setTargetValue(new BigDecimal(target));
        entity.setExpectedDirection(PredictionEntity.OP_LT.equals(op)
                ? PredictionEntity.DIRECTION_DOWN : PredictionEntity.DIRECTION_UP);
        entity.setValidFrom(day);
        entity.setValidTo(day);
        entity.setStatus(PredictionEntity.STATUS_PENDING);
        entity.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return predictionRepository.saveAndFlush(entity);
    }

    /** Adds a condition (read on {@code day}) to an expert prediction. */
    public PredictionEntity withCondition(PredictionEntity p, String metric, String op, String value, LocalDate day) {
        p.setConditionMetric(metric);
        p.setConditionOp(op);
        p.setConditionValue(new BigDecimal(value));
        p.setConditionDay(day);
        return predictionRepository.saveAndFlush(p);
    }

    /** An expert prediction already judged: {@code validated} when {@code hit}, else {@code missed}, resolved at {@code at}. */
    public PredictionEntity resolved(UUID createdBy, String expertKey, boolean hit, Instant at) {
        PredictionEntity p = expert(createdBy, expertKey, "sleep_avg", "lt", "6.5", LocalDate.now().minusDays(1));
        p.setStatus(hit ? PredictionEntity.STATUS_VALIDATED : PredictionEntity.STATUS_MISSED);
        p.setActual("mért: 6,1 óra");
        p.setResolvedAt(at);
        return predictionRepository.saveAndFlush(p);
    }

    /** An expert prediction that expired (never counts). */
    public PredictionEntity expired(UUID createdBy, String expertKey, Instant at) {
        PredictionEntity p = expert(createdBy, expertKey, "sleep_avg", "lt", "6.5", LocalDate.now().minusDays(1));
        p.setStatus(PredictionEntity.STATUS_EXPIRED);
        p.setResolvedAt(at);
        return predictionRepository.saveAndFlush(p);
    }

    /** mezo-r36n9.457: a number-based weekly prediction (expert_key NULL) for the week of {@code weekStart}, pending. */
    public PredictionEntity weekly(UUID createdBy, LocalDate weekStart, String metricKey, String op, String target,
                                   String baseline) {
        PredictionEntity entity = prediction(createdBy, weekStart, metricKey,
                PredictionEntity.OP_GT.equals(op) ? PredictionEntity.DIRECTION_UP : PredictionEntity.DIRECTION_DOWN,
                PredictionEntity.STATUS_PENDING);
        entity.setTitle("A heti alvásátlagod 7 óra fölött lesz.");
        entity.setBasis("Kevesebb késő esti edzés.");
        entity.setTargetOp(op);
        entity.setTargetValue(new BigDecimal(target));
        entity.setBaselineValue(baseline == null ? null : new BigDecimal(baseline));
        return predictionRepository.saveAndFlush(entity);
    }

    /** mezo-r36n9.457: a number-based weekly prediction already closed (validated when {@code hit}) at {@code at}. */
    public PredictionEntity weeklyResolved(UUID createdBy, LocalDate weekStart, boolean hit, Instant at) {
        PredictionEntity p = weekly(createdBy, weekStart, PredictionEntity.METRIC_SLEEP_AVG, "gt", "7.00", "6.90");
        p.setStatus(hit ? PredictionEntity.STATUS_VALIDATED : PredictionEntity.STATUS_MISSED);
        p.setActual(hit ? "7,1 óra lett" : "6,8 óra lett");
        p.setResolvedAt(at);
        return predictionRepository.saveAndFlush(p);
    }
}
