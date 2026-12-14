package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.appnotification.repository.AppNotificationRepository;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.feature.proactive.service.PredictionValidationService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PredictionPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/**
 * Deterministic window-close validation over a FIXED past week so "today" is always after the
 * window (a closed window), and the weight logs sit in known windows.
 *
 * <p>No class-level {@code @Transactional} — an emit-reachable service running under
 * {@code AppNotificationEmitter}'s {@code REQUIRES_NEW} deadlocks against an uncommitted
 * test-user row (bd mezo-gzhp.1 precedent). Isolation comes from {@code ResetDatabase} via
 * {@link AbstractIntegrationTest}.
 */
class PredictionValidationIT extends AbstractIntegrationTest {

    // week Mon 2026-06-22 .. Sun 2026-06-28; baseline = 2026-06-15 .. 2026-06-21
    private static final LocalDate WEEK = LocalDate.of(2026, 6, 22);
    private static final LocalDate AFTER = LocalDate.of(2026, 7, 1);   // window already closed

    @Autowired
    private PredictionValidationService service;

    @Autowired
    private PredictionRepository repository;

    @Autowired
    private AppNotificationRepository appNotificationRepository;

    @Autowired
    private UserPopulator userPopulator;

    @Autowired
    private PredictionPopulator predictionPopulator;

    @Autowired
    private WeightLogPopulator weightLogPopulator;

    @Autowired
    private SleepLogPopulator sleepLogPopulator;

    /** Nights logged in the predicted week (Mon 2026-06-22 onwards). */
    private void weekNights(UUID user, String... hours) {
        for (int i = 0; i < hours.length; i++) {
            sleepLogPopulator.createSleepLog(user, WEEK.plusDays(i), new BigDecimal(hours[i]), null);
        }
    }

    private PredictionEntity reload(PredictionEntity p) {
        return repository.findById(p.getId()).orElseThrow();
    }

    @Test
    void testValidate_threshold_hit() {
        UUID user = userPopulator.createUser("pv-th-hit@test.local").getId();
        PredictionEntity p = predictionPopulator.weekly(user, WEEK, PredictionEntity.METRIC_SLEEP_AVG, "gt", "7.0", "6.9");
        weekNights(user, "7.0", "7.0", "7.2", "7.2");
        assertThat(service.validateClosedWindows(user, AFTER)).isEqualTo(1);
        assertThat(reload(p)).satisfies(r -> {
            assertThat(r.getStatus()).isEqualTo(PredictionEntity.STATUS_VALIDATED);
            assertThat(r.getActual()).isEqualTo("7,1 óra lett");
            assertThat(r.getResolvedAt()).isNotNull();
        });
        assertThat(appNotificationRepository.findByCreatedByAndReadAtIsNullAndDeletedFalse(user))
                .anySatisfy(n -> assertThat(n.getKind()).isEqualTo("prediction_outcome"));
    }

    @Test
    void testValidate_threshold_equalIsMiss() {
        UUID user = userPopulator.createUser("pv-th-eq@test.local").getId();
        PredictionEntity p = predictionPopulator.weekly(user, WEEK, PredictionEntity.METRIC_SLEEP_AVG, "gt", "7.0", "6.9");
        weekNights(user, "7.0", "7.0", "7.0", "7.0");
        service.validateClosedWindows(user, AFTER);
        assertThat(reload(p).getStatus()).isEqualTo(PredictionEntity.STATUS_MISSED);
        assertThat(reload(p).getActual()).isEqualTo("7,0 óra lett");
    }

    @Test
    void testValidate_threshold_workoutsLt() {
        UUID user = userPopulator.createUser("pv-th-lt@test.local").getId();
        PredictionEntity p = predictionPopulator.weekly(user, WEEK, PredictionEntity.METRIC_TRAINING_VOLUME, "lt", "3", "3");
        service.validateClosedWindows(user, AFTER);   // no workout done: 0 < 3
        assertThat(reload(p).getStatus()).isEqualTo(PredictionEntity.STATUS_VALIDATED);
        assertThat(reload(p).getActual()).isEqualTo("0 edzés lett");
    }

    @Test
    void testValidate_staysPending_withinGrace() {
        UUID user = userPopulator.createUser("pv-grace@test.local").getId();
        PredictionEntity p = predictionPopulator.weekly(user, WEEK, PredictionEntity.METRIC_SLEEP_AVG, "gt", "7.0", "6.9");
        weekNights(user, "7.0", "7.0", "7.2");   // three nights: undecided
        assertThat(service.validateClosedWindows(user, WEEK.plusDays(6 + 3))).isZero();
        assertThat(reload(p).getStatus()).isEqualTo(PredictionEntity.STATUS_PENDING);
        assertThat(reload(p).getResolvedAt()).isNull();
    }

    @Test
    void testValidate_expires_afterGrace() {
        UUID user = userPopulator.createUser("pv-expire@test.local").getId();
        PredictionEntity p = predictionPopulator.weekly(user, WEEK, PredictionEntity.METRIC_SLEEP_AVG, "gt", "7.0", "6.9");
        PredictionEntity legacy = predictionPopulator.prediction(user, WEEK, PredictionEntity.METRIC_WEIGHT_TREND,
                PredictionEntity.DIRECTION_DOWN, PredictionEntity.STATUS_PENDING);
        service.validateClosedWindows(user, WEEK.plusDays(6 + 8));
        for (PredictionEntity r : java.util.List.of(reload(p), reload(legacy))) {
            assertThat(r.getStatus()).isEqualTo(PredictionEntity.STATUS_EXPIRED);
            assertThat(r.getActual()).isEqualTo("nem volt elég adat");
            assertThat(r.getResolvedAt()).isNotNull();
        }
        assertThat(appNotificationRepository.findByCreatedByAndReadAtIsNullAndDeletedFalse(user)).isEmpty();
    }

    @Test
    void testValidate_legacy_setsResolvedAt() {
        UUID user = userPopulator.createUser("pv-legacy-resolved@test.local").getId();
        PredictionEntity p = predictionPopulator.prediction(user, WEEK, PredictionEntity.METRIC_WEIGHT_TREND,
                PredictionEntity.DIRECTION_DOWN, PredictionEntity.STATUS_PENDING);
        weightLogPopulator.createWeightLog(user, LocalDate.of(2026, 6, 16), new BigDecimal("79.0"));
        weightLogPopulator.createWeightLog(user, LocalDate.of(2026, 6, 24), new BigDecimal("78.0"));
        service.validateClosedWindows(user, AFTER);
        assertThat(reload(p).getStatus()).isEqualTo(PredictionEntity.STATUS_VALIDATED);
        assertThat(reload(p).getResolvedAt()).isNotNull();
    }

    @Test
    void testValidate_shouldMarkValidated_whenWeightDroppedAsPredicted() {
        UUID user = userPopulator.createUser("pv-ok@test.local").getId();
        predictionPopulator.prediction(user, WEEK, PredictionEntity.METRIC_WEIGHT_TREND,
                PredictionEntity.DIRECTION_DOWN, PredictionEntity.STATUS_PENDING);
        // baseline ~79.0, window ~78.0 → down by ~1.0 kg (> epsilon 0.1)
        weightLogPopulator.createWeightLog(user, LocalDate.of(2026, 6, 16), new BigDecimal("79.0"));
        weightLogPopulator.createWeightLog(user, LocalDate.of(2026, 6, 24), new BigDecimal("78.0"));

        int closed = service.validateClosedWindows(user, AFTER);

        assertThat(closed).isEqualTo(1);
        assertThat(repository.findByCreatedByOrderByValidFromDescGeneratedAtDesc(user).getFirst())
                .satisfies(p -> {
                    assertThat(p.getStatus()).isEqualTo(PredictionEntity.STATUS_VALIDATED);
                    assertThat(p.getActual()).contains("kg");
                });
        assertThat(appNotificationRepository.findByCreatedByAndReadAtIsNullAndDeletedFalse(user))
                .anySatisfy(n -> {
                    assertThat(n.getKind()).isEqualTo("prediction_outcome");
                    assertThat(n.getDeeplink()).isEqualTo("/insights/predictions");
                    assertThat(n.getTitle()).isEqualTo("Bejött egy előrejelzés");
                });
    }

    @Test
    void testValidate_shouldMarkMissed_whenDirectionWrong() {
        UUID user = userPopulator.createUser("pv-miss@test.local").getId();
        predictionPopulator.prediction(user, WEEK, PredictionEntity.METRIC_WEIGHT_TREND,
                PredictionEntity.DIRECTION_UP, PredictionEntity.STATUS_PENDING);
        weightLogPopulator.createWeightLog(user, LocalDate.of(2026, 6, 16), new BigDecimal("79.0"));
        weightLogPopulator.createWeightLog(user, LocalDate.of(2026, 6, 24), new BigDecimal("78.0"));

        service.validateClosedWindows(user, AFTER);

        assertThat(repository.findByCreatedByOrderByValidFromDescGeneratedAtDesc(user).getFirst().getStatus())
                .isEqualTo(PredictionEntity.STATUS_MISSED);
    }

    @Test
    void testValidate_shouldStayPending_whenNoWindowData() {
        UUID user = userPopulator.createUser("pv-nodata@test.local").getId();
        predictionPopulator.prediction(user, WEEK, PredictionEntity.METRIC_WEIGHT_TREND,
                PredictionEntity.DIRECTION_DOWN, PredictionEntity.STATUS_PENDING);

        int closed = service.validateClosedWindows(user, AFTER);

        assertThat(closed).isZero();
        assertThat(repository.findByCreatedByOrderByValidFromDescGeneratedAtDesc(user).getFirst().getStatus())
                .isEqualTo(PredictionEntity.STATUS_PENDING);
    }

    @Test
    void testValidate_shouldSkipOpenWindow_whenValidToNotBeforeToday() {
        UUID user = userPopulator.createUser("pv-open@test.local").getId();
        predictionPopulator.prediction(user, WEEK, PredictionEntity.METRIC_WEIGHT_TREND,
                PredictionEntity.DIRECTION_DOWN, PredictionEntity.STATUS_PENDING);
        weightLogPopulator.createWeightLog(user, LocalDate.of(2026, 6, 16), new BigDecimal("79.0"));
        weightLogPopulator.createWeightLog(user, LocalDate.of(2026, 6, 24), new BigDecimal("78.0"));

        // "today" == the window's last day → valid_to (06-28) is NOT before today → untouched
        int closed = service.validateClosedWindows(user, LocalDate.of(2026, 6, 28));

        assertThat(closed).isZero();
        assertThat(repository.findByCreatedByOrderByValidFromDescGeneratedAtDesc(user).getFirst().getStatus())
                .isEqualTo(PredictionEntity.STATUS_PENDING);
    }

    @Test
    void testValidate_shouldSkipExpertRows() {
        UUID user = userPopulator.createUser("pv-expert@test.local").getId();
        PredictionEntity expert = predictionPopulator.expert(user, "edzo", "sleep_avg", "lt", "6.5", WEEK);

        int closed = service.validateClosedWindows(user, AFTER);

        assertThat(closed).isZero();
        assertThat(repository.findById(expert.getId()).orElseThrow().getStatus())
                .isEqualTo(PredictionEntity.STATUS_PENDING);
        assertThat(appNotificationRepository.findByCreatedByAndReadAtIsNullAndDeletedFalse(user)).isEmpty();
    }
}
