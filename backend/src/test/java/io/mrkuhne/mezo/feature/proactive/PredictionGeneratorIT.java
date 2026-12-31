package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.appnotification.repository.AppNotificationRepository;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.feature.proactive.service.PredictionGenerator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.FeedbackPopulator;
import io.mrkuhne.mezo.support.populator.PredictionPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * The {@code [fake-prediction:{…}]} sentinel rides a check-in note — the prediction gather renders
 * the V0.3 snapshot (for next-week context), so the check-in channel IS in the payload.
 *
 * <p>No class-level {@code @Transactional} — an emit-reachable service running under
 * {@code AppNotificationEmitter}'s {@code REQUIRES_NEW} deadlocks against an uncommitted
 * test-user row (bd mezo-gzhp.1 precedent). Isolation comes from {@code ResetDatabase} via
 * {@link AbstractIntegrationTest}.
 */
@ActiveProfiles("companion-fake")
// two scripted predictions do not fit the default 200-character note cut in the snapshot the fake reads
@TestPropertySource(properties = "mezo.companion.snapshot.checkin-note-max-chars=1000")
class PredictionGeneratorIT extends AbstractIntegrationTest {

    private static final LocalDate WEEK_START =
            LocalDate.now().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));

    @Autowired
    private PredictionGenerator generator;

    @Autowired
    private PredictionRepository repository;

    @Autowired
    private AppNotificationRepository appNotificationRepository;

    @Autowired
    private UserPopulator userPopulator;

    @Autowired
    private PatternPopulator patternPopulator;

    @Autowired
    private CheckInPopulator checkInPopulator;

    @Autowired
    private SleepLogPopulator sleepLogPopulator;

    @Autowired
    private WeightLogPopulator weightLogPopulator;

    @Autowired
    private PredictionPopulator predictionPopulator;

    @Autowired
    private FeedbackPopulator feedbackPopulator;

    /** Last week's nights (Mon..): 4 of them average 6.9 h, enough for a sleep baseline. */
    private void lastWeekSleep(UUID user, String... hours) {
        for (int i = 0; i < hours.length; i++) {
            sleepLogPopulator.createSleepLog(user, WEEK_START.minusDays(7).plusDays(i), new BigDecimal(hours[i]), null);
        }
    }

    /** Plants the fake model answer (a JSON array of prediction objects) on the check-in note of the day it is made for. */
    private void answer(UUID user, String predictionsJson) {
        checkInPopulator.createCheckIn(user, WEEK_START, "20:00", 3, 2,
                "[fake-prediction:{\"predictions\":" + predictionsJson + "}]");
    }

    private static String sleep(String op, String value) {
        return "{\"title\":\"Alvás 7\",\"basis\":\"C\",\"patternIndex\":0,"
                + "\"metricKey\":\"sleep_avg\",\"targetOp\":\"" + op + "\",\"targetValue\":" + value + "}";
    }

    @Test
    void testGather_shouldComposeSnapshotCandidatesAndCatalog_whenConfirmedPatternExists() {
        UUID user = userPopulator.createUser("pg-gather@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        lastWeekSleep(user, "6.6", "7.0", "7.0", "7.0");
        PredictionGenerator.PredictionGather gather = generator.gather(user, WEEK_START);
        assertThat(gather).isNotNull();
        assertThat(gather.payload())
                .contains("AKTUÁLIS ÁLLAPOT")
                .contains("MINTA-JELÖLTEK")
                .contains("METRIKA-KATALÓGUS: weight_trend | sleep_avg | training_volume")
                .contains("MŰVELETEK: lt | gt")
                .contains("MÚLT HÉT")
                .contains("sleep_avg: 6.9 óra (heti átlag)")
                .contains("weight_trend: nincs adat")
                .contains("training_volume: 0 edzésnap (terem vagy sport)")
                .doesNotContain("VISSZAJELZÉS");
        assertThat(gather.candidates()).hasSize(1);
    }

    @Test
    void testGather_listsLastWeekAndFeedback() {
        UUID user = userPopulator.createUser("pg-feedback@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        PredictionEntity rated = predictionPopulator.weeklyResolved(user, WEEK_START.minusDays(7), true, Instant.now());
        predictionPopulator.weeklyResolved(user, WEEK_START.minusDays(14), false, Instant.now().minusSeconds(3600));
        feedbackPopulator.createVerdict(user, "prediction", rated.getId(), "up", null);
        assertThat(generator.gather(user, WEEK_START).payload())
                .contains("VISSZAJELZÉS")
                .contains("A heti alvásátlagod 7 óra fölött lesz. (sleep_avg; bejött; hasznos)")
                .doesNotContain("nem jött be; ");   // the unrated one is not listed
    }

    @Test
    void testGather_shouldReturnNull_whenNoConfirmedPattern() {
        UUID user = userPopulator.createUser("pg-empty@test.local").getId();
        // a PROPOSED pattern does NOT count — only confirmed grounds a prediction
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_PROPOSED);
        assertThat(generator.gather(user, WEEK_START)).isNull();
    }

    @Test
    void testGenerate_storesThresholdAndBaseline() {
        UUID user = userPopulator.createUser("pg-gen@test.local").getId();
        PatternEntity confirmedPattern =
                patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        lastWeekSleep(user, "6.6", "7.0", "7.0", "7.0");
        answer(user, "[" + sleep("gt", "7.0") + "]");
        List<PredictionEntity> saved = generator.generate(user, WEEK_START);
        assertThat(saved).hasSize(1);
        PredictionEntity p = saved.getFirst();
        assertThat(p.getTitle()).isEqualTo("Alvás 7");
        assertThat(p.getMetricKey()).isEqualTo(PredictionEntity.METRIC_SLEEP_AVG);
        assertThat(p.getTargetOp()).isEqualTo(PredictionEntity.OP_GT);
        assertThat(p.getTargetValue()).isEqualByComparingTo("7.00");
        assertThat(p.getBaselineValue()).isEqualByComparingTo("6.90");
        assertThat(p.getExpectedDirection()).isEqualTo(PredictionEntity.DIRECTION_UP);
        assertThat(p.getExpertKey()).isNull();
        assertThat(p.getSourcePatternId()).isEqualTo(confirmedPattern.getId());
        assertThat(p.getValidFrom()).isEqualTo(WEEK_START);
        assertThat(p.getValidTo()).isEqualTo(WEEK_START.plusDays(6));
        assertThat(p.getStatus()).isEqualTo(PredictionEntity.STATUS_PENDING);
        assertThat(appNotificationRepository.findByCreatedByAndReadAtIsNullAndDeletedFalse(user))
                .anySatisfy(n -> {
                    assertThat(n.getKind()).isEqualTo("prediction_new");
                    assertThat(n.getDeeplink()).isEqualTo("/insights/predictions");
                });
    }

    @Test
    void testGenerate_dropsMetricWithoutBaseline() {
        UUID user = userPopulator.createUser("pg-thin@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        lastWeekSleep(user, "6.6", "7.0", "7.0");   // three nights: no baseline
        answer(user, "[" + sleep("gt", "7.0") + "]");
        assertThat(generator.generate(user, WEEK_START)).isEmpty();
    }

    @Test
    void testGenerate_parsesStringAndCommaValue() {
        UUID user = userPopulator.createUser("pg-comma@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        lastWeekSleep(user, "6.6", "7.0", "7.0", "7.0");
        weightLogPopulator.createWeightLog(user, WEEK_START.minusDays(6), new BigDecimal("82.0"));
        weightLogPopulator.createWeightLog(user, WEEK_START.minusDays(2), new BigDecimal("82.8"));
        answer(user, "[" + sleep("gt", "\"7,0\"") + ","
                + "{\"title\":\"S\",\"basis\":\"b\",\"patternIndex\":0,\"metricKey\":\"weight_trend\","
                + "\"targetOp\":\"lt\",\"targetValue\":\"abc\"}]");
        List<PredictionEntity> saved = generator.generate(user, WEEK_START);
        assertThat(saved).singleElement().satisfies(p -> {
            assertThat(p.getMetricKey()).isEqualTo(PredictionEntity.METRIC_SLEEP_AVG);
            assertThat(p.getTargetValue()).isEqualByComparingTo("7.00");
        });
    }

    @Test
    void testGenerate_onePerMetric() {
        UUID user = userPopulator.createUser("pg-onemetric@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        lastWeekSleep(user, "6.6", "7.0", "7.0", "7.0");
        answer(user, "[" + sleep("gt", "7.0") + "," + sleep("lt", "6.5") + "]");
        assertThat(generator.generate(user, WEEK_START)).hasSize(1);
    }

    @Test
    void testGenerate_dropsTooFarThreshold() {
        UUID user = userPopulator.createUser("pg-far@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        lastWeekSleep(user, "6.6", "7.0", "7.0", "7.0");
        answer(user, "[" + sleep("gt", "2.0") + "]");
        assertThat(generator.generate(user, WEEK_START)).isEmpty();
    }

    @Test
    void testGenerate_shouldDropRow_whenMetricKeyInvalid() {
        UUID user = userPopulator.createUser("pg-drop@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        lastWeekSleep(user, "6.6", "7.0", "7.0", "7.0");
        answer(user, "[{\"title\":\"Bad\",\"basis\":\"x\",\"patternIndex\":0,\"metricKey\":\"nonsense\","
                + "\"targetOp\":\"gt\",\"targetValue\":7}]");
        assertThat(generator.generate(user, WEEK_START)).isEmpty();
    }

    @Test
    void testGenerate_shouldBeIdempotent_whenWeekAlreadyHasRows() {
        UUID user = userPopulator.createUser("pg-idem@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        lastWeekSleep(user, "6.6", "7.0", "7.0", "7.0");
        answer(user, "[" + sleep("gt", "7.0") + "]");
        assertThat(generator.generate(user, WEEK_START)).hasSize(1);
        assertThat(generator.generate(user, WEEK_START)).isEmpty();   // second call: no new LLM call, no new rows
        assertThat(repository.findByCreatedByOrderByValidFromDescGeneratedAtDesc(user)).hasSize(1);
    }

    @Test
    void testGenerate_rerunsWhenOnlyLegacyRowsThisWeek() {
        UUID user = userPopulator.createUser("pg-legacy@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        lastWeekSleep(user, "6.6", "7.0", "7.0", "7.0");
        predictionPopulator.prediction(user, WEEK_START, PredictionEntity.METRIC_SLEEP_AVG,
                PredictionEntity.DIRECTION_UP, PredictionEntity.STATUS_PENDING);   // a retired direction row
        answer(user, "[" + sleep("gt", "7.0") + "]");
        assertThat(generator.generate(user, WEEK_START)).hasSize(1);
    }

    @Test
    void testGenerate_shouldReturnEmpty_whenAnswerUnparseable() {
        UUID user = userPopulator.createUser("pg-bad@test.local").getId();
        patternPopulator.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
        // matches the (brace-delimited) sentinel but is not valid JSON ⇒ parse fails ⇒ no rows
        checkInPopulator.createCheckIn(user, LocalDate.now(), "20:00", 3, 2,
                "[fake-prediction:{not valid json}]");
        assertThat(generator.generate(user, WEEK_START)).isEmpty();
    }
}
