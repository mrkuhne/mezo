package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.concurrent.atomic.AtomicInteger;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * P1 prediction crons: weekly Monday-morning generation + daily deterministic window-close
 * validation (the H1 two-methods-one-switch idiom). Both today/current-week only, no backfill;
 * idempotent; per-user failures isolated.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH,
                FeaturesConfiguration.PREDICTION_JOB_SWITCH},
        havingValue = "true")
public class PredictionJob {

    private final UserFanOut userFanOut;
    private final PredictionGenerator generator;
    private final PredictionValidationService validationService;
    private final LearningPauseService learningPause;

    @Scheduled(cron = "${mezo.proactive.prediction.cron}")
    public void runWeekly() {
        LocalDate weekStart = LocalDate.now().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        AtomicInteger generated = new AtomicInteger();
        userFanOut.forEachUserAllowed("Prediction weekly", io.mrkuhne.mezo.techcore.credit.CreditFeature.PREDICTION,
                io.mrkuhne.mezo.techcore.credit.CreditDays.today(), user -> {
            if (learningPause.allDaysPaused(user.getId(), weekStart.minusDays(7), weekStart.minusDays(1))) {
                return; // mezo-rrjxe ("Most ne tanulj"): no new predictions off a week paused end to end
            }
            try {
                generated.addAndGet(generator.generate(user.getId(), weekStart).size());
            } catch (Exception e) {
                log.warn("Prediction generation failed for user {} week {}", user.getId(), weekStart, e);
            }
        });
        log.info("Prediction weekly run for {}: {} prediction(s) generated", weekStart, generated.get());
    }

    @Scheduled(cron = "${mezo.proactive.prediction.validation-cron}")
    public void runValidation() {
        LocalDate today = LocalDate.now();
        AtomicInteger closed = new AtomicInteger();
        userFanOut.forEachActiveUser("Prediction validation", user -> {
            try {
                closed.addAndGet(validationService.validateClosedWindows(user.getId(), today));
            } catch (Exception e) {
                log.warn("Prediction validation failed for user {} on {}", user.getId(), today, e);
            }
        });
        log.info("Prediction validation run for {}: {} window(s) closed", today, closed.get());
    }
}
