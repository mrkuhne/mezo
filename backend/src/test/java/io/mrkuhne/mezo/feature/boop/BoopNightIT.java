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
import io.mrkuhne.mezo.support.populator.DaytimeSleepPopulator;
import io.mrkuhne.mezo.support.populator.HealthSamplePopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import io.mrkuhne.mezo.support.populator.WearableWorkoutPopulator;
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
    @Autowired private DaytimeSleepPopulator daytimeSleeps;
    @Autowired private HealthSamplePopulator samples;
    @Autowired private WearableWorkoutPopulator workouts;
    @Autowired private MealPopulator meals;
    @Autowired private WaterLogPopulator water;
    @Autowired private RunningPopulator runs;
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

        BoopNight corrected = service.get(user, DAY, NOW);
        assertThat(corrected.getReviewState()).isEqualTo("writing");
        assertThat(corrected.getReview().getAiWords()).isFalse(); // the old words are about another night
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

    /** The evening before the night: what is known, what stands out, and new words when more of it arrives. */
    @Test
    void testGet_shouldTellWhatHappenedBeforeTheNight() {
        fakeLlm.scriptBoopNight();
        UUID user = user("evening");
        for (int back = 7; back >= 1; back--) {
            ring(user, DAY.minusDays(back), "7.00");
            evening(user, DAY.minusDays(back), 62, 62, 62, 62, 62, 62, 62);
        }
        ring(user, DAY, "5.83");
        evening(user, DAY, 62, 63, 95, 99, 97, 93, 62, 62);

        BoopNight first = service.get(user, DAY, NOW);
        assertThat(first.getBefore().getItems()).extracting(i -> i.getKind()).contains("pulse", "bedtime");
        assertThat(first.getBefore().getItems()).filteredOn(i -> i.getKind().equals("pulse")).singleElement()
            .satisfies(p -> {
                assertThat(p.getNotable()).isTrue();
                assertThat(p.getTime()).isEqualTo("22:10");
                assertThat(p.getText()).contains("20 percen át 96 körül járt", "62 a szokásos");
            });
        assertThat(first.getBefore().getSays()).contains("magas"); // the rule words while the model writes
        assertThat(first.getBefore().getNotSeen()).contains("étkezést");

        service.prepare(user, DAY, NOW).join();
        BoopNight written = service.get(user, DAY, NOW.plusSeconds(20));
        assertThat(written.getReviewState()).isEqualTo("ready");
        assertThat(written.getBefore().getSays()).startsWith("Későn, a szokásosnál később");

        Instant start = DAY.minusDays(1).atTime(20, 0).atZone(ZoneId.of("Europe/Budapest")).toInstant();
        workouts.createWorkout(user, "late-volleyball", DAY.minusDays(1), "volleyball", start, start.plusSeconds(7200));
        BoopNight later = service.get(user, DAY, NOW.plusSeconds(60));
        assertThat(later.getReviewState()).isEqualTo("writing");
        assertThat(later.getBefore().getItems()).extracting(i -> i.getTitle()).contains("Röplabda");
        assertThat(later.getBefore().getItems()).extracting(i -> i.getTitle()).doesNotContain("Magas pulzus"); // the match explains it
    }

    /** mezo-r36n9.634: the night is the one the words are about, so they stay until the new ones are there. */
    @Test
    void testGet_shouldKeepTheWrittenWords_whileNewOnesAreWritten_whenOnlyTheEveningChanged() {
        fakeLlm.scriptBoopNight();
        UUID user = user("kept");
        ring(user, DAY.minusDays(1), "7.00");
        ring(user, DAY, "5.83");
        service.prepare(user, DAY, NOW).join();

        daytimeSleeps.createDaytimeSleep(user, DAY.minusDays(1), "15:20", "20:45", 290);

        BoopNight during = service.get(user, DAY, NOW.plusSeconds(60));
        assertThat(during.getReviewState()).isEqualTo("writing");
        assertThat(during.getReview().getAiWords()).isTrue();
        assertThat(during.getReview().getHeadline()).isEqualTo(AI_HEADLINE);
        assertThat(during.getBefore().getSays()).contains("lefekvés előtt már aludtál"); // what is new is named at once

        service.prepare(user, DAY, NOW.plusSeconds(60)).join();
        assertThat(service.get(user, DAY, NOW.plusSeconds(90)).getReviewState()).isEqualTo("ready");
        assertThat(fakeLlm.boopNightCallCount()).isEqualTo(2);
        assertThat(rows(user)).isEqualTo(1);
    }

    /** mezo-r36n9.634: a rewrite that gives nothing usable does not take the model's words away. */
    @Test
    void testPrepare_shouldKeepTheWrittenWords_whenTheRewriteGivesNothingUsable() {
        String invented = FakeCompanionLlm.BOOP_NIGHT_CANNED_ANSWER.replace("nem az első ilyen", "nem az első 97 perces");
        fakeLlm.scriptBoopNight();
        UUID user = user("kept-failed");
        ring(user, DAY.minusDays(1), "7.00");
        ring(user, DAY, "5.83");
        service.prepare(user, DAY, NOW).join();
        daytimeSleeps.createDaytimeSleep(user, DAY.minusDays(1), "15:20", "20:45", 290);

        fakeLlm.scriptBoopNight(invented, invented);
        service.prepare(user, DAY, NOW.plusSeconds(60)).join();

        BoopNight after = service.get(user, DAY, NOW.plusSeconds(90));
        assertThat(after.getReviewState()).isEqualTo("ready"); // the model is not asked again at once
        assertThat(after.getReview().getAiWords()).isTrue();
        assertThat(after.getReview().getHeadline()).isEqualTo(AI_HEADLINE);
        assertThat(service.get(user, DAY, NOW.plusSeconds(60 + 11 * 60)).getReviewState()).isEqualTo("writing");
    }

    /** A row from before night_part was kept cannot be told to be about this night: the rule words, as before. */
    @Test
    void testGet_shouldAnswerTheRuleWords_whenTheStoredRowDoesNotSayWhichNightItIsAbout() {
        fakeLlm.scriptBoopNight();
        UUID user = user("older-row");
        ring(user, DAY.minusDays(1), "7.00");
        ring(user, DAY, "5.83");
        service.prepare(user, DAY, NOW).join();
        jdbc.update("update boop_night_review set night_part = null where created_by = ?", user);
        daytimeSleeps.createDaytimeSleep(user, DAY.minusDays(1), "15:20", "20:45", 290);

        BoopNight during = service.get(user, DAY, NOW.plusSeconds(60));
        assertThat(during.getReviewState()).isEqualTo("writing");
        assertThat(during.getReview().getAiWords()).isFalse();
    }

    @Test
    void testPrepare_shouldLeaveAPastDayAlone() {
        fakeLlm.scriptBoopNight();
        UUID user = user("past");
        ring(user, DAY.minusDays(1), "7.00");

        service.prepare(user, DAY.minusDays(1), NOW).join();

        assertThat(fakeLlm.boopNightCallCount()).isZero();
        assertThat(rows(user)).isZero();
    }

    /** mezo-r36n9.618: an afternoon sleep is listed on its own, and the night after it is told about it. */
    @Test
    void testGet_shouldKeepADaytimeSleepApart_andMentionItAtTheNextNight() {
        fakeLlm.scriptBoopNight();
        UUID user = user("nap");
        ring(user, DAY.minusDays(1), "7.00");
        ring(user, DAY, "5.83");
        service.prepare(user, DAY, NOW).join();
        assertThat(service.get(user, DAY, NOW).getReviewState()).isEqualTo("ready");

        daytimeSleeps.createDaytimeSleep(user, DAY.minusDays(1), "15:20", "20:45", 290);

        BoopNight night = service.get(user, DAY, NOW.plusSeconds(60));
        assertThat(night.getReviewState()).isEqualTo("writing"); // the words knew nothing of it
        assertThat(night.getNights()).hasSize(2);
        assertThat(night.getDaytime()).singleElement().satisfies(d -> {
            assertThat(d.getDate()).isEqualTo("2026-11-09");
            assertThat(d.getStart()).isEqualTo("15:20");
            assertThat(d.getEnd()).isEqualTo("20:45");
            assertThat(d.getTotalMin()).isEqualTo(290);
        });
        assertThat(night.getBefore().getItems()).filteredOn(i -> i.getKind().equals("nap")).singleElement().satisfies(i -> {
            assertThat(i.getTitle()).isEqualTo("Nappali alvás");
            assertThat(i.getNotable()).isTrue();
        });
        assertThat(night.getBefore().getSays()).contains("lefekvés előtt már aludtál");
    }

    /** A day on which he slept only in the afternoon has no night, so nothing is told as one. */
    @Test
    void testGet_shouldHaveNoReview_whenThereWasOnlyADaytimeSleep() {
        UUID user = user("only-nap");
        daytimeSleeps.createDaytimeSleep(user, DAY, "15:20", "20:45", 290);

        BoopNight day = service.get(user, DAY, NOW);

        assertThat(day.getReviewState()).isEqualTo("none");
        assertThat(day.getNights()).isEmpty();
        assertThat(day.getDaytime()).hasSize(1);
        assertThat(day.getBefore()).isNull();
    }

    /** What he eats and drinks after waking belongs to the day, not to the evening before: the words stay as they are. */
    @Test
    void testGet_shouldLeaveTheMorningOutOfTheEvening() {
        fakeLlm.scriptBoopNight();
        UUID user = user("breakfast");
        ring(user, DAY, "5.83");
        service.prepare(user, DAY, NOW).join();
        String notSeen = service.get(user, DAY, NOW).getBefore().getNotSeen();
        assertThat(notSeen).contains("étkezést", "folyadékot");

        meals.createBareMealAt(user, DAY, "breakfast", LocalTime.of(8, 0));
        water.createWaterLog(user, DAY, 500);

        BoopNight later = service.get(user, DAY, NOW.plusSeconds(3600));
        assertThat(later.getBefore().getNotSeen()).isEqualTo(notSeen);
        assertThat(later.getReviewState()).isEqualTo("ready"); // not written and paid again
    }

    /** A run log has a day but no clock time: the evening's high pulse may be that run. */
    @Test
    void testGet_shouldNotCallAHighPulseUnexplained_whenARunWasLoggedThatDay() {
        fakeLlm.scriptBoopNight();
        UUID user = user("run");
        for (int back = 7; back >= 1; back--) {
            ring(user, DAY.minusDays(back), "7.00");
            evening(user, DAY.minusDays(back), 62, 62, 62, 62, 62, 62, 62);
        }
        ring(user, DAY, "5.83");
        evening(user, DAY, 62, 63, 95, 99, 97, 93, 62, 62);
        UUID block = runs.createBlock(user, "Futás", "active").getId();
        runs.createRunLog(user, block, 1, "tue-sprint", DAY.minusDays(1), 6, 8, null, null, 30);

        assertThat(service.get(user, DAY, NOW).getBefore().getItems()).filteredOn(i -> i.getKind().equals("pulse"))
            .singleElement().satisfies(p -> {
                assertThat(p.getNotable()).isFalse();
                assertThat(p.getText()).doesNotContain("nem látok");
            });
    }

    /** Words that cannot be kept are not paid for again and again. */
    @Test
    void testPrepare_shouldStopAskingTheModel_whenTheNightKeepsChanging() {
        fakeLlm.scriptBoopNight();
        UUID user = user("changing");
        SleepLogEntity night = ring(user, DAY, "5.00");
        for (int i = 1; i <= 9; i++) {
            night.setSleepingHr(50 + i);
            sleepRepository.saveAndFlush(night);
            service.prepare(user, DAY, NOW).join();
        }
        assertThat(fakeLlm.boopNightCallCount()).isEqualTo(6);
        assertThat(service.get(user, DAY, NOW).getReviewState()).isEqualTo("ready");
        assertThat(service.get(user, DAY, NOW).getReview().getParagraphs()).isNotEmpty();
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

    /** Five-minute pulse buckets from 22:00 of the evening before the night. */
    private void evening(UUID user, LocalDate night, int... bpm) {
        Instant from = night.minusDays(1).atTime(22, 0).atZone(ZoneId.of("Europe/Budapest")).toInstant();
        for (int i = 0; i < bpm.length; i++) {
            samples.createSample(user, "hr-" + night + "-" + i, "heart_rate", from.plusSeconds(300L * i), bpm[i]);
        }
    }

    private int rows(UUID user) {
        return jdbc.queryForObject("select count(*) from boop_night_review where created_by = ?", Integer.class, user);
    }
}
