package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.feature.proactive.service.DailyMetricReader;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * CODE judges the experts' predictions (Szakértők, mezo-r36n9.362 S3) — never the AI. For a pending expert prediction
 * whose window has closed ({@code valid_to < today}):
 * <ol>
 *   <li>a condition whose value is missing waits until {@code valid_to + 3}, then the row is {@code expired};</li>
 *   <li>a condition that did not happen → {@code expired} (it never counts, neither as a hit nor a miss);</li>
 *   <li>the target's daily mean over the window missing → wait / {@code expired} the same way;</li>
 *   <li>otherwise {@code validated} (the comparator holds) or {@code missed}.</li>
 * </ol>
 * Missing data is never a miss. {@code actual} is the code-formatted „mért: 6,1 óra”; {@code resolved_at} is stamped.
 * Quiet: no notification, and the legacy {@code PredictionValidationService} skips these rows.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.CHARACTER_SWITCH, FeaturesConfiguration.COMPANION_SWITCH,
        FeaturesConfiguration.PROACTIVE_SWITCH}, havingValue = "true")
public class ExpertPredictionJudge {

    /** A value that has not arrived this many days after the window closed never will. */
    static final int GRACE_DAYS = 3;

    private final PredictionRepository predictions;
    private final DailyMetricReader metrics;
    private final LearningPauseService learningPause;

    /** Judges every due expert prediction of {@code owner}; the number of rows that left „pending”. */
    @Transactional
    public int judge(UUID owner, LocalDate today) {
        int resolved = 0;
        for (PredictionEntity p : predictions.findByCreatedByAndExpertKeyIsNotNullAndStatusAndValidToBefore(
                owner, PredictionEntity.STATUS_PENDING, today)) {
            if (judgeOne(owner, p, today)) {
                predictions.saveAndFlush(p);
                resolved++;
            }
        }
        return resolved;
    }

    /** {@code true} when the row's status changed. */
    private boolean judgeOne(UUID owner, PredictionEntity p, LocalDate today) {
        // "Most ne tanulj": a paused day is no material — a window paused throughout never counts, and a paused
        // condition day or paused measurements are left out of the verdict.
        Set<LocalDate> paused = learningPause.pausedDays(owner, p.getValidFrom(), p.getValidTo());
        if (paused.size() >= java.time.temporal.ChronoUnit.DAYS.between(p.getValidFrom(), p.getValidTo()) + 1) {
            return expire(p, "A jóslat napjaiban szünetelt a tanulás, ezért nem számít.");
        }
        if (p.getConditionMetric() != null) {
            if (p.getConditionDay() != null && learningPause.isPausedDay(owner, p.getConditionDay())) {
                return expire(p, "A feltétel napján szünetelt a tanulás, ezért nem számít.");
            }
            Optional<BigDecimal> condition = metrics.value(owner, p.getConditionMetric(), p.getConditionDay());
            if (condition.isEmpty()) {
                return expireWhenGraceOver(p, today, "A feltételhez nem volt mérés.");
            }
            if (!holds(p.getConditionOp(), condition.get(), p.getConditionValue())) {
                return expire(p, "A feltétel nem teljesült, ezért nem számít.");
            }
        }
        Map<LocalDate, BigDecimal> values = new java.util.HashMap<>(
                metrics.values(owner, p.getMetricKey(), p.getValidFrom(), p.getValidTo()));
        values.keySet().removeAll(paused);
        if (values.isEmpty()) {
            return expireWhenGraceOver(p, today, "Nem volt hozzá mérés.");
        }
        BigDecimal mean = values.values().stream().reduce(BigDecimal.ZERO, BigDecimal::add)
                .divide(BigDecimal.valueOf(values.size()), 2, RoundingMode.HALF_UP);
        p.setStatus(holds(p.getTargetOp(), mean, p.getTargetValue())
                ? PredictionEntity.STATUS_VALIDATED : PredictionEntity.STATUS_MISSED);
        p.setActual("mért: " + CouncilExperimentService.hu(mean) + unit(p.getMetricKey()));
        p.setResolvedAt(Instant.now());
        return true;
    }

    private boolean expireWhenGraceOver(PredictionEntity p, LocalDate today, String why) {
        return today.isAfter(p.getValidTo().plusDays(GRACE_DAYS)) && expire(p, why);
    }

    private boolean expire(PredictionEntity p, String why) {
        p.setStatus(PredictionEntity.STATUS_EXPIRED);
        p.setActual(why);
        p.setResolvedAt(Instant.now());
        return true;
    }

    /** Strict comparison: a value equal to the target is neither „below” nor „above”. */
    static boolean holds(String op, BigDecimal value, BigDecimal target) {
        int cmp = value.compareTo(target);
        return PredictionEntity.OP_LT.equals(op) ? cmp < 0 : cmp > 0;
    }

    private static String unit(String metric) {
        return DailyMetricReader.SLEEP_AVG.equals(metric) ? " óra" : " (1–10)";
    }
}
