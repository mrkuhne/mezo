package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.appnotification.domain.AppNotificationKind;
import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationEmitter;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * P1 deterministic prediction validation (spec §5 "a job evaluates closed windows deterministically
 * where possible"): PURE CODE, LLM-free. For each pending prediction whose window has closed
 * (valid_to &lt; today), the shared {@link MetricWindowEvaluator} compares the window's metric against
 * the preceding 7 days and the status flips to validated|missed with a code-formatted {@code actual}.
 * No data in either compare window ⇒ the row stays pending (honest — no fabricated verdict).
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class PredictionValidationService {

    /** Days after a week's end that late data may still decide it (mezo-r36n9.457). */
    static final int GRACE_DAYS = 7;

    private final PredictionRepository predictionRepository;
    private final MetricWindowEvaluator evaluator;
    private final AppNotificationEmitter appNotificationEmitter;

    @Transactional
    public int validateClosedWindows(UUID userId, LocalDate today) {
        List<PredictionEntity> due = predictionRepository
                .findByCreatedByAndStatusAndValidToBeforeAndExpertKeyIsNull(userId, PredictionEntity.STATUS_PENDING, today);
        int closed = 0;
        for (PredictionEntity p : due) {
            String status;
            String actual;
            if (p.getTargetValue() != null) {
                // mezo-r36n9.457: a number-based week is judged by its own value against the threshold (strict lt/gt)
                BigDecimal value = evaluator.windowValue(userId, p.getMetricKey(), p.getValidFrom(), p.getValidTo());
                if (value == null) {
                    closed += expireIfPastGrace(p, today);
                    continue;
                }
                int cmp = value.compareTo(p.getTargetValue());
                boolean hit = PredictionEntity.OP_GT.equals(p.getTargetOp()) ? cmp > 0 : cmp < 0;
                status = hit ? PredictionEntity.STATUS_VALIDATED : PredictionEntity.STATUS_MISSED;
                actual = WeekOutcomeText.of(p.getMetricKey(), value);
            } else {
                MetricWindowEvaluator.Verdict v = evaluator.evaluate(
                        userId, p.getMetricKey(), p.getValidFrom(), p.getValidTo(),
                        p.getValidFrom().minusDays(7), p.getValidFrom().minusDays(1));
                if (v == null) {
                    closed += expireIfPastGrace(p, today);   // no data in a compare window — pending until the grace ends
                    continue;
                }
                status = v.direction().equals(p.getExpectedDirection())
                        ? PredictionEntity.STATUS_VALIDATED
                        : PredictionEntity.STATUS_MISSED;
                actual = v.actualText();
            }
            p.setStatus(status);
            p.setActual(actual);
            p.setResolvedAt(Instant.now());
            predictionRepository.saveAndFlush(p);
            closed++;
            boolean validated = PredictionEntity.STATUS_VALIDATED.equals(p.getStatus());
            appNotificationEmitter.emit(userId, AppNotificationKind.PREDICTION_OUTCOME,
                    validated ? "Bejött egy előrejelzés" : "Egy előrejelzés nem vált be",
                    "„" + p.getTitle() + "” — " + p.getActual(),
                    AppNotificationKind.PREDICTION_OUTCOME.deeplink(), p.getId(),
                    "prediction_outcome:" + p.getId());
        }
        return closed;
    }

    /**
     * mezo-r36n9.457: a week still undecidable {@value #GRACE_DAYS} days after it ended is closed as expired —
     * „nem volt elég adat”, never counted, no notification. Returns 1 when it expired the row.
     */
    private int expireIfPastGrace(PredictionEntity p, LocalDate today) {
        if (!today.isAfter(p.getValidTo().plusDays(GRACE_DAYS))) {
            return 0;
        }
        p.setStatus(PredictionEntity.STATUS_EXPIRED);
        p.setActual(WeekOutcomeText.NOT_ENOUGH_DATA);
        p.setResolvedAt(Instant.now());
        predictionRepository.saveAndFlush(p);
        return 1;
    }
}
