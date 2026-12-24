package io.mrkuhne.mezo.feature.boop;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.BoopBrief;
import io.mrkuhne.mezo.api.dto.BoopMetric;
import io.mrkuhne.mezo.api.dto.BoopRegeneracio;
import io.mrkuhne.mezo.api.dto.BoopRegeneracioContributor;
import io.mrkuhne.mezo.api.dto.BoopObservation;
import io.mrkuhne.mezo.api.dto.PatternDecisionRequest;
import io.mrkuhne.mezo.feature.boop.entity.BoopBriefEntity;
import io.mrkuhne.mezo.feature.boop.repository.BoopBriefRepository;
import io.mrkuhne.mezo.feature.boop.service.BoopBriefService;
import io.mrkuhne.mezo.feature.boop.service.RuleVerdicts;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.PatternService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/** Boop S3 Task 6 (mezo-r36n9.7): the cached morning brief — one row per owner and day, input-hash
 *  reuse without an LLM call, regeneration on new input, the manual regeneration cap. */
@Transactional
@ActiveProfiles("companion-fake")
class BoopBriefServiceIT extends AbstractIntegrationTest {

    private static final ZoneId BUDAPEST = ZoneId.of("Europe/Budapest");
    private static final LocalDate DAY = LocalDate.parse("2026-11-10");
    /** 08:30 Budapest on DAY. */
    private static final Instant NOW = LocalDateTime.of(DAY, java.time.LocalTime.of(8, 30)).atZone(BUDAPEST).toInstant();

    @Autowired private BoopBriefService service;
    @Autowired private BoopBriefRepository briefs;
    @Autowired private FakeCompanionLlm fakeLlm;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private SleepLogPopulator sleepLogs;
    @Autowired private io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository sleepLogRows;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private PatternPopulator patterns;
    @Autowired private PatternService patternService;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private IntentionPopulator intentions;
    @Autowired private io.mrkuhne.mezo.support.populator.DailyMetricPopulator metricPopulator;
    @Autowired private io.mrkuhne.mezo.feature.wearable.repository.DailyMetricRepository metrics;
    @Autowired private io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository checkInRows;
    @Autowired private tools.jackson.databind.ObjectMapper objectMapper;
    @Autowired private jakarta.persistence.EntityManager em;

    // ── Regeneráció v2 (mezo-r36n9.288.21): the number is live, the words are stored, the past is closed ──

    private static BoopMetric metric(BoopBrief b, BoopMetric.KeyEnum key) {
        return b.getMetrics().stream().filter(m -> m.getKey() == key).findFirst().orElseThrow();
    }

    private static Integer points(BoopBrief b, String key) {
        return b.getRegeneracio().getContributors().stream().filter(c -> c.getKey().equals(key)).findFirst()
            .orElseThrow().getPoints();
    }

    private void assertAddsUp(BoopBrief b) {
        int sum = b.getRegeneracio().getContributors().stream().map(BoopRegeneracioContributor::getPoints)
            .filter(java.util.Objects::nonNull).mapToInt(Integer::intValue).sum();
        assertThat(metric(b, BoopMetric.KeyEnum.FORMA).getScore()).isEqualTo(70 + sum);
    }

    /** Rewrites the stored payload as an older version would have left it. */
    private void rewrite(UUID user, LocalDate day, java.util.function.Consumer<BoopBrief> change) {
        BoopBriefEntity row = briefs.findByCreatedByAndDate(user, day).orElseThrow();
        BoopBrief b = objectMapper.readValue(row.getPayload(), BoopBrief.class);
        change.accept(b);
        row.setPayload(objectMapper.writeValueAsString(b));
        briefs.saveAndFlush(row);
        em.clear();
    }

    @Test
    void aLateOrCorrectedPulseMovesTheNumberAtTheNextOpen() {
        UUID user = databasePopulator.populateUser("regen-pulse@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.20"), 8); // 90 % → 85
        for (int i = 1; i <= 8; i++) {
            metricPopulator.createDay(user, DAY.minusDays(i), 8000, 58);
        }
        var today = metricPopulator.createDay(user, DAY, 3000, 58);
        today.setRestingHr(null);
        metrics.saveAndFlush(today);

        BoopBrief first = service.get(user, DAY, NOW);
        assertThat(points(first, "pulzus")).isNull();
        assertAddsUp(first);

        // the first pulse of the day: at most one new set of words, because Kapacitás gains a factor
        today.setRestingHr(58);
        metrics.saveAndFlush(today);
        BoopBrief arrived = service.get(user, DAY, NOW.plusSeconds(300));
        assertThat(points(arrived, "pulzus")).isZero();
        assertAddsUp(arrived);

        int calls = fakeLlm.boopBriefCallCount();
        today.setRestingHr(59); // half an SD floor above the usual: 61
        metrics.saveAndFlush(today);
        BoopBrief second = service.get(user, DAY, NOW.plusSeconds(600));

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(calls);
        assertThat(second.getGeneratedAt()).isEqualTo(arrived.getGeneratedAt());
        assertThat(points(second, "pulzus")).isNegative();
        assertThat(metric(second, BoopMetric.KeyEnum.PULZUS).getScore()).isEqualTo(61);
        assertThat(metric(second, BoopMetric.KeyEnum.PULZUS).getDisplay()).isEqualTo("59 bpm");
        assertThat(metric(second, BoopMetric.KeyEnum.FORMA).getScore())
            .isLessThan(metric(first, BoopMetric.KeyEnum.FORMA).getScore());
        assertThat(second.getDay().getRestingHrWeek().getLast()).isEqualTo(59);
        assertAddsUp(second);
    }

    /** A ring writes no resting pulse (mezo-r36n9.526): the night's pulse is the signal, and the brief says so. */
    @Test
    void theNightPulseIsTheSignalAndIsNamedOnTheWire_whenNoRestingPulseArrives() {
        UUID user = databasePopulator.populateUser("regen-nightpulse@test.local");
        for (int i = 8; i >= 0; i--) {
            var night = sleepLogs.createSleepLog(user, DAY.minusDays(i), new BigDecimal("7.20"), 8);
            night.setSleepingHr(52);
            sleepLogRows.saveAndFlush(night);
        }

        BoopBrief b = service.get(user, DAY, NOW);

        var pulse = b.getRegeneracio().getContributors().stream().filter(c -> c.getKey().equals("pulzus"))
            .findFirst().orElseThrow();
        assertThat(pulse.getLabel()).isEqualTo("Éjszakai pulzus");
        assertThat(pulse.getPoints()).isZero();
        assertThat(b.getDay().getPulseKind()).isEqualTo(io.mrkuhne.mezo.api.dto.BoopDay.PulseKindEnum.NIGHT);
        assertThat(b.getDay().getRestingHrWeek().getLast()).isEqualTo(52);
        assertThat(b.getDay().getSleep().getSleepingHr()).isEqualTo(52);
        assertThat(metric(b, BoopMetric.KeyEnum.PULZUS).getCaption()).isEqualTo("éjszakai pulzus");
        assertThat(b.getRegeneracio().getPulseWait()).as("eight earlier nights: the pulse has its usual value").isNull();
        assertAddsUp(b);
    }

    /** mezo-r36n9.526: while a result is not ready the brief says what it has of what it needs. */
    @Test
    void theBriefCarriesTheWaitingCounts_whileThePulseAndTheWeekAreNotReady() {
        UUID user = databasePopulator.populateUser("regen-waits@test.local");
        for (int i = 3; i >= 0; i--) {
            var night = sleepLogs.createSleepLog(user, DAY.minusDays(i), new BigDecimal("7.20"), 8);
            night.setSleepingHr(52);
            sleepLogRows.saveAndFlush(night);
        }

        BoopBrief b = service.get(user, DAY, NOW);

        var pulse = b.getRegeneracio().getPulseWait();
        assertThat(pulse.getState()).isEqualTo(io.mrkuhne.mezo.api.dto.WaitProgress.StateEnum.COLLECTING);
        assertThat(pulse.getCounts()).singleElement().satisfies(c -> {
            assertThat(c.getHave()).isEqualTo(3);
            assertThat(c.getNeed()).isEqualTo(7);
            assertThat(c.getUnit()).isEqualTo(io.mrkuhne.mezo.api.dto.WaitCount.UnitEnum.NIGHT);
        });
        assertThat(b.getTerheles().getWeek()).isNull();
        assertThat(b.getTerheles().getWeekWait().getCounts()).singleElement().satisfies(c -> {
            assertThat(c.getHave()).isZero();
            assertThat(c.getNeed()).isEqualTo(6);
            assertThat(c.getUnit()).isEqualTo(io.mrkuhne.mezo.api.dto.WaitCount.UnitEnum.TRAINING_DAY);
        });
        // the stored brief read again carries the live counts
        BoopBrief again = service.get(user, DAY, NOW.plusSeconds(60));
        assertThat(again.getRegeneracio().getPulseWait().getCounts().getFirst().getHave()).isEqualTo(3);
        assertThat(again.getTerheles().getWeekWait()).isNotNull();
    }

    @Test
    void theRestingPulseStaysTheSignal_whenTheDayHasOne() {
        UUID user = databasePopulator.populateUser("regen-restingkind@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.20"), 8);
        for (int i = 0; i <= 8; i++) {
            metricPopulator.createDay(user, DAY.minusDays(i), 8000, 58);
        }

        BoopBrief b = service.get(user, DAY, NOW);

        assertThat(b.getDay().getPulseKind()).isEqualTo(io.mrkuhne.mezo.api.dto.BoopDay.PulseKindEnum.RESTING);
        assertThat(b.getRegeneracio().getContributors().stream().filter(c -> c.getKey().equals("pulzus"))
            .findFirst().orElseThrow().getLabel()).isEqualTo("Nyugalmi pulzus");
    }

    /** New words only when the answers turn the other way, so „fáradtan ébredtél" never stands beside a plus. */
    @Test
    void anEditedCheckinMovesTheNumberAndNewWordsComeOnlyWhenItTurns() {
        UUID user = databasePopulator.populateUser("regen-checkin@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.20"), 8);
        var row = checkIns.createCheckIn(user, DAY, "06:30", c -> c.setRested(4));
        BoopBrief first = service.get(user, DAY, NOW);
        int calls = fakeLlm.boopBriefCallCount();
        assertThat(points(first, "checkin")).isEqualTo(-3);

        row.setRested(3);
        checkInRows.saveAndFlush(row);
        BoopBrief lower = service.get(user, DAY, NOW.plusSeconds(600));
        assertThat(points(lower, "checkin")).isEqualTo(-6);
        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(calls);

        row.setRested(9);
        checkInRows.saveAndFlush(row);
        BoopBrief turned = service.get(user, DAY, NOW.plusSeconds(1200));
        assertThat(points(turned, "checkin")).isEqualTo(8);
        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(calls + 1);
        assertAddsUp(turned);
    }

    @Test
    void pastDayKeepsItsStoredScoreAndItsBandFollowsIt() {
        UUID user = databasePopulator.populateUser("regen-past@test.local");
        LocalDate past = DAY.minusDays(1);
        sleepLogs.createSleepLog(user, past, new BigDecimal("8.00"), 8);
        service.get(user, past, NOW);
        int calls = fakeLlm.boopBriefCallCount();
        rewrite(user, past, b -> {
            metric(b, BoopMetric.KeyEnum.FORMA).setScore(40);
            b.setRegeneracio(null);
        });

        BoopBrief b = service.get(user, past, NOW);

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(calls);
        assertThat(metric(b, BoopMetric.KeyEnum.FORMA).getScore()).isEqualTo(40);
        assertThat(b.getRegeneracio()).isNull();
        assertThat(b.getTerheles().getTargetMin()).isEqualTo(15); // the band of 40, not of the live score
    }

    /** Stored while it was today, opened the next day: the words may be new, the number is not. */
    @Test
    void aDayStoredAsTodayKeepsItsScoreWhenOpenedLater() {
        UUID user = databasePopulator.populateUser("regen-yesterday@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.20"), 8);
        service.get(user, DAY, NOW);
        rewrite(user, DAY, b -> { // as the earlier formula left it
            b.setState(BoopBrief.StateEnum.TIRED);
            metric(b, BoopMetric.KeyEnum.FORMA).setScore(40);
            metric(b, BoopMetric.KeyEnum.FORMA).setDisplay("40");
            b.setRegeneracio(null);
        });

        for (int i = 0; i < 2; i++) { // the regeneration, then the stored read
            BoopBrief b = service.get(user, DAY, NOW.plus(java.time.Duration.ofDays(1)));
            assertThat(metric(b, BoopMetric.KeyEnum.FORMA).getScore()).isEqualTo(40);
            assertThat(metric(b, BoopMetric.KeyEnum.FORMA).getDisplay()).isEqualTo("40");
            assertThat(b.getState()).isEqualTo(BoopBrief.StateEnum.TIRED);
            assertThat(b.getRegeneracio()).isNull();
            assertThat(b.getTerheles().getTargetMin()).isEqualTo(15);
        }
    }

    @Test
    void aDayStoredAsTodayKeepsItsBreakdownToo() {
        UUID user = databasePopulator.populateUser("regen-yesterday2@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.20"), 8);
        BoopBrief today = service.get(user, DAY, NOW);

        BoopBrief later = service.get(user, DAY, NOW.plus(java.time.Duration.ofDays(1)));

        assertThat(later.getRegeneracio()).isEqualTo(today.getRegeneracio());
        assertAddsUp(later);
    }

    /** A watch gap: enough readings in 60 days, too few lately for Kapacitás to notice the pulse. */
    @Test
    void theFirstPulseAfterAWatchGapRefreshesTheWordsThatSaidThereWasNone() {
        UUID user = databasePopulator.populateUser("regen-gap@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.20"), 8);
        for (int i = 35; i <= 44; i++) {
            metricPopulator.createDay(user, DAY.minusDays(i), 8000, 58);
        }
        var today = metricPopulator.createDay(user, DAY, 3000, 58);
        today.setRestingHr(null);
        metrics.saveAndFlush(today);
        service.get(user, DAY, NOW);
        int calls = fakeLlm.boopBriefCallCount();

        today.setRestingHr(58);
        metrics.saveAndFlush(today);
        BoopBrief b = service.get(user, DAY, NOW.plusSeconds(300));

        assertThat(points(b, "pulzus")).isZero();
        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(calls + 1);
    }

    @Test
    void aStoredBriefWithoutTheBlockGetsItToday() {
        UUID user = databasePopulator.populateUser("regen-old@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.20"), 8);
        service.get(user, DAY, NOW);
        int calls = fakeLlm.boopBriefCallCount();
        rewrite(user, DAY, b -> b.setRegeneracio(null));

        BoopBrief b = service.get(user, DAY, NOW.plusSeconds(600));

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(calls);
        assertThat(b.getRegeneracio()).isNotNull();
        assertAddsUp(b);
    }

    @Test
    void anEstimateSaysSoAndNoDataNamesWhatIsMissing() {
        UUID user = databasePopulator.populateUser("regen-estimate@test.local");
        assertThat(metric(service.get(user, DAY, NOW), BoopMetric.KeyEnum.FORMA).getHeadline())
            .isEqualTo(RuleVerdicts.NO_DATA_HEADLINE);
        sleepLogs.createSleepLog(user, DAY.minusDays(2), new BigDecimal("7.20"), 8);
        sleepLogs.createSleepLog(user, DAY.minusDays(3), new BigDecimal("7.20"), 8);

        BoopBrief b = service.get(user, DAY, NOW);

        assertThat(b.getRegeneracio().getState()).isEqualTo(BoopRegeneracio.StateEnum.ESTIMATE);
        assertThat(metric(b, BoopMetric.KeyEnum.FORMA).getCaption()).isEqualTo("Becslés, 1 adatból");
        assertThat(b.getRegeneracio().getSleepWeekAvgMin()).isEqualTo(432);
        assertThat(b.getRegeneracio().getSleepTargetMin()).isEqualTo(480);
    }

    @Test
    void testGet_shouldCreateOneRowWithTheFullBrief_whenFirstCall() {
        UUID user = databasePopulator.populateUser("brief-first@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.50"), 8);

        BoopBrief b = service.get(user, DAY, NOW);

        assertThat(rows(user)).isEqualTo(1);
        BoopBriefEntity row = briefs.findByCreatedByAndDate(user, DAY).orElseThrow();
        assertThat(row.getRegenCount()).isZero();
        assertThat(row.getInputHash()).hasSize(64);
        assertThat(b.getDate()).isEqualTo("2026-11-10");
        assertThat(b.getGeneratedAt()).isNotNull();
        assertThat(b.getState()).isEqualTo(BoopBrief.StateEnum.GOOD); // one night is enough
        assertThat(b.getNightsKnown()).isEqualTo(1);
        assertThat(b.getMetrics()).extracting(BoopMetric::getKey).containsExactly(
            BoopMetric.KeyEnum.FORMA, BoopMetric.KeyEnum.ALVAS, BoopMetric.KeyEnum.MOZGAS,
            BoopMetric.KeyEnum.FUEL, BoopMetric.KeyEnum.PULZUS);
        assertThat(b.getMetrics()).allSatisfy(m -> {
            assertThat(m.getDisplay()).isNotBlank();
            assertThat(m.getHeadline()).isNotBlank();
            assertThat(m.getSentence()).isNotBlank();
        });
        BoopMetric forma = b.getMetrics().getFirst();
        assertThat(forma.getScore()).isEqualTo(91); // 450 of 480 minutes: 100 − 150·0.0625
        assertThat(forma.getCaption()).isNull();
        assertThat(b.getRegeneracio().getState()).isEqualTo(BoopRegeneracio.StateEnum.OK);
        assertThat(b.getRegeneracio().getUsedSignals()).isEqualTo(1);
        assertThat(b.getRegeneracio().getPossibleSignals()).isEqualTo(4);
        assertThat(b.getRegeneracio().getContributors()).extracting(BoopRegeneracioContributor::getKey)
            .containsExactly("alvas", "pulzus", "terheles", "checkin");
        assertThat(b.getMetrics().get(1).getScore()).isNotNull(); // alvás from the night
        assertThat(b.getEnergy().getHourly()).hasSize(19).allSatisfy(v -> assertThat(v).isBetween(0.0, 1.0));
        assertThat(b.getBrief()).isNotEmpty();
        assertThat(b.getTonightTip()).isNotBlank();
        assertThat(b.getDay().getSleep()).isNotNull();
        assertThat(b.getDay().getSleep().getTotalMin()).isEqualTo(450);
        assertThat(b.getDay().getSleep().getDeepMin()).isNull(); // manual row: no stages
        assertThat(b.getDay().getStepsGoal()).isEqualTo(9000);
        assertThat(b.getDay().getSteps()).isNull(); // M1: no wearable day is null, never a fake 0
        assertThat(b.getDay().getActiveKcal()).isNull();
        assertThat(b.getMetrics().get(2).getDisplay()).isEqualTo("–");
        assertThat(b.getMetrics().get(2).getScore()).isNull(); // no wearable day: no fake 0 level
        assertThat(b.getDay().getDeepSleepWeek()).hasSize(7);
        assertThat(b.getDay().getCalendar().getBusySlots()).hasSize(72);
    }

    @Test
    void testGet_shouldReuseTheStoredBriefWithoutAnLlmCall_whenInputsUnchanged() {
        UUID user = databasePopulator.populateUser("brief-cache@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.00"), 7);
        int before = fakeLlm.boopBriefCallCount();

        BoopBrief first = service.get(user, DAY, NOW);
        BoopBrief second = service.get(user, DAY, NOW.plusSeconds(3600));

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(before + 1);
        assertThat(rows(user)).isEqualTo(1);
        assertThat(second.getGeneratedAt().toInstant()).isEqualTo(first.getGeneratedAt().toInstant());
        assertThat(second.getMetrics()).isEqualTo(first.getMetrics());
        assertThat(second.getEnergy()).isEqualTo(first.getEnergy());
    }

    @Test
    void testGet_shouldRegenerate_whenANewNightArrives() {
        UUID user = databasePopulator.populateUser("brief-night@test.local");
        int before = fakeLlm.boopBriefCallCount();
        BoopBrief first = service.get(user, DAY, NOW);
        String firstHash = briefs.findByCreatedByAndDate(user, DAY).orElseThrow().getInputHash();
        assertThat(first.getDay().getSleep()).isNull();

        sleepLogs.createSleepLog(user, DAY, new BigDecimal("8.00"), 9);
        BoopBrief second = service.get(user, DAY, NOW);

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(before + 2);
        assertThat(rows(user)).isEqualTo(1);
        BoopBriefEntity row = briefs.findByCreatedByAndDate(user, DAY).orElseThrow();
        assertThat(row.getInputHash()).isNotEqualTo(firstHash);
        assertThat(row.getRegenCount()).isZero(); // automatic regeneration is not a manual one
        assertThat(second.getDay().getSleep()).isNotNull();
        assertThat(second.getDay().getSleep().getTotalMin()).isEqualTo(480);
    }

    @Test
    void testRegenerate_shouldRefuseWith409_whenTheDailyLimitIsUsedUp() {
        UUID user = databasePopulator.populateUser("brief-regen@test.local");
        service.get(user, DAY, NOW);
        int before = fakeLlm.boopBriefCallCount();

        for (int i = 0; i < 3; i++) {
            assertThat(service.regenerate(user, DAY, NOW)).isNotNull();
        }
        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(before + 3); // a manual regeneration always calls
        assertThat(briefs.findByCreatedByAndDate(user, DAY).orElseThrow().getRegenCount()).isEqualTo(3);

        assertThatThrownBy(() -> service.regenerate(user, DAY, NOW))
            .isInstanceOf(SystemRuntimeErrorException.class)
            .hasMessage("BOOP_REGENERATE_LIMIT_REACHED")
            .satisfies(ex -> assertThat(((SystemRuntimeErrorException) ex).getStatus()).isEqualTo(HttpStatus.CONFLICT));
        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(before + 3); // refused before the LLM
        assertThat(briefs.findByCreatedByAndDate(user, DAY).orElseThrow().getRegenCount()).isEqualTo(3);
    }

    @Test
    void testRegenerate_shouldCreateTheRow_whenNoBriefExistsYet() {
        UUID user = databasePopulator.populateUser("brief-regen-first@test.local");

        service.regenerate(user, DAY, NOW);

        assertThat(briefs.findByCreatedByAndDate(user, DAY).orElseThrow().getRegenCount()).isEqualTo(1);
    }

    @Test
    void testGet_shouldKeepBriefsPerOwner_whenTwoUsersAskForTheSameDay() {
        UUID a = databasePopulator.populateUser("brief-a@test.local");
        UUID b = databasePopulator.populateUser("brief-b@test.local");
        sleepLogs.createSleepLog(a, DAY, new BigDecimal("7.50"), 8);

        BoopBrief briefA = service.get(a, DAY, NOW);
        BoopBrief briefB = service.get(b, DAY, NOW);
        service.regenerate(b, DAY, NOW);

        assertThat(briefA.getDay().getSleep()).isNotNull();
        assertThat(briefB.getDay().getSleep()).isNull();
        assertThat(rows(a)).isEqualTo(1);
        assertThat(rows(b)).isEqualTo(1);
        assertThat(briefs.findByCreatedByAndDate(a, DAY).orElseThrow().getRegenCount()).isZero();
    }

    @Test
    void testGet_shouldJudgeAPastDayAsOfItsEnd_whenTheDateIsBeforeToday() {
        UUID user = databasePopulator.populateUser("brief-past@test.local");
        Instant earlyToday = LocalDateTime.of(DAY, java.time.LocalTime.of(5, 0)).atZone(BUDAPEST).toInstant();

        BoopBrief today = service.get(user, DAY, earlyToday);
        BoopBrief yesterday = service.get(user, DAY.minusDays(1), earlyToday);

        // 05:00 today: too early for a fuel score; yesterday is judged at its end: 0 kcal of the target.
        assertThat(today.getMetrics().get(3).getScore()).isNull();
        assertThat(yesterday.getMetrics().get(3).getScore()).isZero();
    }

    @Test
    void testGet_shouldRefuseWith400_whenTheDateIsAfterTodayInTheOwnerZone() {
        UUID user = databasePopulator.populateUser("brief-future@test.local");

        assertThatThrownBy(() -> service.get(user, DAY.plusDays(1), NOW))
            .isInstanceOf(SystemRuntimeErrorException.class)
            .satisfies(ex -> assertThat(((SystemRuntimeErrorException) ex).getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
        assertThatThrownBy(() -> service.regenerate(user, DAY.plusDays(1), NOW))
            .isInstanceOf(SystemRuntimeErrorException.class)
            .satisfies(ex -> assertThat(((SystemRuntimeErrorException) ex).getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
        assertThat(rows(user)).isZero();
    }

    @Test
    void testRegenerate_shouldCountAtomically_whenAConcurrentRegenerateAlreadyUsedTheLastOne() {
        UUID user = databasePopulator.populateUser("brief-regen-race@test.local");
        service.get(user, DAY, NOW);
        service.regenerate(user, DAY, NOW);
        service.regenerate(user, DAY, NOW); // this session's entity now says 2
        // A concurrent request commits the third regeneration behind this persistence context's back.
        jdbc.update("update boop_brief set regen_count = 3 where created_by = ?", user);

        assertThatThrownBy(() -> service.regenerate(user, DAY, NOW))
            .isInstanceOf(SystemRuntimeErrorException.class)
            .hasMessage("BOOP_REGENERATE_LIMIT_REACHED");
        assertThat(jdbc.queryForObject("select regen_count from boop_brief where created_by = ?", Integer.class, user))
            .isEqualTo(3);
    }

    @Test
    void testGet_shouldNeverWriteBackAnOlderRegenCount_whenTheHashChangesAfterAConcurrentRegenerate() {
        UUID user = databasePopulator.populateUser("brief-regen-keep@test.local");
        service.get(user, DAY, NOW); // this session's entity says 0
        jdbc.update("update boop_brief set regen_count = 2 where created_by = ?", user);

        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.00"), 7); // new hash → the GET rewrites the row
        service.get(user, DAY, NOW);

        assertThat(jdbc.queryForObject("select regen_count from boop_brief where created_by = ?", Integer.class, user))
            .isEqualTo(2);
    }

    // ---- final review I1: what the brief SHOWS (observations, check-ins, intention) is in the hash

    @Test
    void testGet_shouldRegenerateWithoutTheDecidedObservation_whenAPatternIsDecided() {
        UUID user = databasePopulator.populateUser("brief-decide@test.local");
        PatternEntity p = patterns.createPattern(user, "pair-decide", "Későn eszel, rosszabbul alszol");
        BoopBrief first = service.get(user, DAY, NOW);
        assertThat(first.getDay().getObservations()).extracting(BoopObservation::getId)
            .containsExactly(p.getId().toString());
        int before = fakeLlm.boopBriefCallCount();

        patternService.decide(user, p.getId(), new PatternDecisionRequest().decision("confirm"));
        BoopBrief second = service.get(user, DAY, NOW);

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(before + 1);
        assertThat(second.getDay().getObservations()).isEmpty();
    }

    @Test
    void testGet_shouldRegenerate_whenACheckInIsDoneElsewhere() {
        UUID user = databasePopulator.populateUser("brief-checkin@test.local");
        BoopBrief first = service.get(user, DAY, NOW);
        assertThat(first.getDay().getCheckins().getFirst().getDone()).isFalse();
        int before = fakeLlm.boopBriefCallCount();

        checkIns.createCheckIn(user, DAY, "06:30", 4, 2, null); // the morning slot, done on the web
        BoopBrief second = service.get(user, DAY, NOW);

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(before + 1);
        assertThat(second.getDay().getCheckins().getFirst().getDone()).isTrue();
    }

    @Test
    void testGet_shouldRegenerate_whenTheIntentionChanges() {
        UUID user = databasePopulator.populateUser("brief-intention@test.local");
        service.get(user, DAY, NOW);
        int before = fakeLlm.boopBriefCallCount();

        intentions.focus(user, DAY, "Séta ebéd után");
        BoopBrief second = service.get(user, DAY, NOW);

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(before + 1);
        assertThat(second.getDay().getIntention().getFoci()).containsExactly("Séta ebéd után");
    }

    // ---- final review I2: a coarse time-of-day bucket (reggel / délután / este) is in the hash

    @Test
    void testGet_shouldRegenerate_whenTheTimeOfDayBucketChangesFromMorningToEvening() {
        UUID user = databasePopulator.populateUser("brief-bucket@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.00"), 7);
        int before = fakeLlm.boopBriefCallCount();

        BoopBrief morning = service.get(user, DAY, at(9, 0));
        BoopBrief evening = service.get(user, DAY, at(19, 0));

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(before + 2);
        assertThat(evening.getGeneratedAt().toInstant()).isAfter(morning.getGeneratedAt().toInstant());
    }

    @Test
    void testGet_shouldReuseTheStoredBrief_whenTwoGetsFallInTheSameMorningBucket() {
        UUID user = databasePopulator.populateUser("brief-bucket-same@test.local");
        sleepLogs.createSleepLog(user, DAY, new BigDecimal("7.00"), 7);
        int before = fakeLlm.boopBriefCallCount();

        BoopBrief nine = service.get(user, DAY, at(9, 0));
        BoopBrief ten = service.get(user, DAY, at(10, 0));

        assertThat(fakeLlm.boopBriefCallCount()).isEqualTo(before + 1);
        assertThat(ten.getGeneratedAt().toInstant()).isEqualTo(nine.getGeneratedAt().toInstant());
    }

    private static Instant at(int hour, int minute) {
        return LocalDateTime.of(DAY, LocalTime.of(hour, minute)).atZone(BUDAPEST).toInstant();
    }

    private int rows(UUID user) {
        return jdbc.queryForObject("select count(*) from boop_brief where created_by = ?", Integer.class, user);
    }
}
