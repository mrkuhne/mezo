package io.mrkuhne.mezo.feature.boop;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.BoopNight;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepHypnogram;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.boop.service.BoopNightService;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

/** mezo-r36n9.595: the sleep page's nights and the evaluation written once per night, off the request. */
@ActiveProfiles("companion-fake")
class BoopNightIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.parse("2026-11-10");
    private static final Instant NOW = LocalDateTime.of(DAY, LocalTime.of(8, 30)).atZone(ZoneId.of("Europe/Budapest"))
        .toInstant();
    private static final String AI_HEADLINE = "Rövid, de nyugodt éjszaka volt";

    @Autowired private BoopNightService service;
    @Autowired private FakeCompanionLlm fakeLlm;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private SleepLogPopulator sleepLogs;
    @Autowired private SleepLogRepository sleepRepository;
    @Autowired private JdbcTemplate jdbc;

    @AfterEach
    void clearScript() {
        fakeLlm.scriptBoopNight();
    }

    @Test
    void testGet_shouldAnswerAtOnceAndHaveTheEvaluationReadyNextTime() {
        fakeLlm.scriptBoopNight();
        UUID user = user("ready");
        ring(user, DAY.minusDays(2), "7.00");
        ring(user, DAY, "5.83");

        BoopNight first = service.get(user, DAY, NOW);
        assertThat(first.getReviewState()).isEqualTo("writing");
        assertThat(first.getReview().getAiWords()).isFalse();
        assertThat(first.getReview().getParagraphs()).isNotEmpty(); // the rule words, never an empty card
        assertThat(first.getNights()).extracting(n -> n.getDate()).containsExactly("2026-11-08", "2026-11-10");
        assertThat(first.getNights().getLast().getHypnogram()).isNotEmpty();
        assertThat(first.getNights().getLast().getSleepingHr()).isEqualTo(52);

        service.prepare(user, DAY, NOW).join();
        BoopNight next = service.get(user, DAY, NOW.plusSeconds(20));
        assertThat(next.getReviewState()).isEqualTo("ready");
        assertThat(next.getReview().getHeadline()).isEqualTo(AI_HEADLINE);
        assertThat(next.getReview().getAiWords()).isTrue();
        assertThat(next.getReview().getTonight()).isNotBlank();

        service.get(user, DAY, NOW.plusSeconds(8 * 3600)); // the whole day reads the same words
        assertThat(fakeLlm.boopNightCallCount()).isEqualTo(1);
    }

    @Test
    void testPrepare_shouldWriteAgain_whenTheNightWasCorrected() {
        fakeLlm.scriptBoopNight();
        UUID user = user("corrected");
        SleepLogEntity night = ring(user, DAY, "9.50");
        service.prepare(user, DAY, NOW).join();
        night.setDurationH(new BigDecimal("6.18"));
        sleepRepository.saveAndFlush(night);

        assertThat(service.get(user, DAY, NOW).getReviewState()).isEqualTo("writing"); // the old words are about another night
        service.prepare(user, DAY, NOW).join();
        assertThat(service.get(user, DAY, NOW).getReviewState()).isEqualTo("ready");
        assertThat(rows(user)).isEqualTo(1);
    }

    @Test
    void testPrepare_shouldAskOnceMoreThenKeepTheRuleWords_whenTheModelInventsANumber() {
        String invented = FakeCompanionLlm.BOOP_NIGHT_CANNED_ANSWER.replace("nem az első ilyen", "nem az első 97 perces");
        UUID user = user("invented");
        ring(user, DAY, "5.83");

        fakeLlm.scriptBoopNight(invented);
        service.prepare(user, DAY, NOW).join();
        assertThat(fakeLlm.boopNightCallCount()).isEqualTo(2);
        assertThat(service.get(user, DAY, NOW).getReview().getHeadline()).isEqualTo(AI_HEADLINE);

        UUID other = user("invented-twice");
        ring(other, DAY, "5.83");
        fakeLlm.scriptBoopNight(invented, invented);
        service.prepare(other, DAY, NOW).join();
        BoopNight kept = service.get(other, DAY, NOW.plusSeconds(60));
        assertThat(kept.getReviewState()).isEqualTo("ready");
        assertThat(kept.getReview().getAiWords()).isFalse();
        assertThat(String.join(" ", kept.getReview().getParagraphs())).doesNotContain("97");
        assertThat(service.get(other, DAY, NOW.plusSeconds(11 * 60)).getReviewState()).isEqualTo("writing"); // tried again
    }

    /** No night, a past day nobody evaluated, a day that has not come. */
    @Test
    void testGet_shouldClaimNothing_whenThereIsNoNightToSpeakOf() {
        fakeLlm.scriptBoopNight();
        UUID user = user("none");
        ring(user, DAY.minusDays(1), "7.00");

        BoopNight today = service.get(user, DAY, NOW);
        assertThat(today.getReviewState()).isEqualTo("none");
        assertThat(today.getReview()).isNull();
        assertThat(today.getNights()).hasSize(1);
        assertThat(service.get(user, DAY.minusDays(1), NOW).getReviewState()).isEqualTo("none");
        assertThat(fakeLlm.boopNightCallCount()).isZero();
        assertThatThrownBy(() -> service.get(user, DAY.plusDays(1), NOW)).isNotNull();
    }

    private UUID user(String name) {
        return databasePopulator.populateUser("night-" + name + "@test.local");
    }

    private SleepLogEntity ring(UUID user, LocalDate date, String hours) {
        SleepLogEntity e = sleepLogs.createTrackerSleepLog(user, date, "00:35", "06:50", new BigDecimal(hours), null, null,
            375, 25, 200, 85, 65, null, "apple_health", new SleepHypnogram(5, "AALLLLDDDDDDDDLLLLLLLLAAARRRRRRRRRR"), null);
        e.setSourceApp("Oura");
        e.setSleepingHr(52);
        return sleepRepository.saveAndFlush(e);
    }

    private int rows(UUID user) {
        return jdbc.queryForObject("select count(*) from boop_night_review where created_by = ?", Integer.class, user);
    }
}
