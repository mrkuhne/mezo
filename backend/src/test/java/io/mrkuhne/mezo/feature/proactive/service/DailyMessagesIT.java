package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.lifelog.service.FindingShelf;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.BoopBriefPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.CompanionMessagePopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.DayReviewPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.Base64;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.function.Supplier;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas's three messages of the day (mezo-r36n9.574): when each is due, that a failed one is made up once and never
 * more, and what the model is told he already read. The clock is a parameter; the night listener is {@code NightArrivesIT}.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.contextual-feed.enabled=true",
    "mezo.techcore.cron.feed-job.enabled=true",
    "mezo.proactive.feed.night-delay-seconds=0"
})
class DailyMessagesIT extends AbstractIntegrationTest {

    @Autowired private DailyMessageMaker maker;
    @Autowired private CompanionMessageRepository repository;
    @Autowired private FakeCompanionLlm fake;
    @Autowired private UserPopulator users;
    @Autowired private DailySummaryPopulator summaries;
    @Autowired private SleepLogPopulator sleeps;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private CompanionMessagePopulator messages;
    @Autowired private BoopBriefPopulator briefs;
    @Autowired private DayReviewPopulator reviews;

    private final LocalDate today = LocalDate.now();

    private UUID activeUser() {
        UUID user = users.createUser().getId();
        summaries.summary(user, today.minusDays(1), "Tegnap pihenőnap volt.");
        return user;
    }

    private void script(UUID user, String answer) {
        checkIns.createCheckIn(user, today, "06:30", 4, 2, "[fake-contextual-json:"
            + Base64.getEncoder().encodeToString(answer.getBytes(StandardCharsets.UTF_8)) + "]");
    }

    private List<String> kinds(UUID user) {
        return repository.findByCreatedByAndMessageDateOrderByGeneratedAtAsc(user, today).stream()
            .map(CompanionMessageEntity::getKind).toList();
    }

    @ParameterizedTest
    @CsvSource(nullValues = "-", value = {
        "04:50, false, -", "04:50, true, -", "06:00, false, -", "06:00, true, morning", "10:50, false, -",
        "11:00, false, morning", "12:20, true, morning", "12:30, true, midday", "16:50, false, midday",
        "17:00, true, -", "20:20, true, -", "20:30, true, evening", "23:40, false, evening", "23:50, true, -"})
    void makeDue_shouldMakeOnlyTheMessageOfTheClock_whenTicked(LocalTime clock, boolean night, String expected) {
        UUID user = activeUser();
        if (night) {
            sleeps.createSleepLog(user, today, new BigDecimal("7.0"), 4);
        }

        maker.makeDue(user, today.atTime(clock));

        assertThat(kinds(user)).isEqualTo(expected == null ? List.of() : List.of(expected));
    }

    @Test
    void claimAttempt_shouldLetOnlyOneThrough_whenTwoServersAskAtOnce() {
        UUID user = activeUser();
        Instant at = Instant.now();
        Supplier<Integer> claim = () -> repository.claimAttempt(user, today, "midday", at, at.minusSeconds(900), 2);

        var claims = Stream.generate(() -> CompletableFuture.supplyAsync(claim)).limit(6).toList();

        assertThat(claims.stream().mapToInt(CompletableFuture::join).sum()).isEqualTo(1);
    }

    @Test
    void makeDue_shouldNotCallTheModelAgain_whenTheMessageExists() {
        UUID user = activeUser();
        maker.makeDue(user, today.atTime(12, 30));
        int calls = fake.feedSmartCallCount();

        maker.makeDue(user, today.atTime(13, 30));

        assertThat(fake.feedSmartCallCount()).isEqualTo(calls);
        assertThat(kinds(user)).containsExactly("midday");
    }

    @Test
    void makeDue_shouldMakeUpAFailedMessageOnce_andNeverMore() {
        UUID user = activeUser();
        checkIns.createCheckIn(user, today, "06:30", 4, 2, "[fake-contextual-malformed]");
        int before = fake.feedSmartCallCount();

        maker.makeDue(user, today.atTime(12, 30));
        maker.makeDue(user, today.atTime(12, 40)); // inside the wait
        assertThat(fake.feedSmartCallCount() - before).isEqualTo(1);

        maker.makeDue(user, today.atTime(12, 50));
        maker.makeDue(user, today.atTime(14, 0));
        maker.makeDue(user, today.atTime(16, 0));
        assertThat(fake.feedSmartCallCount() - before).as("one try and one make-up").isEqualTo(2);
        assertThat(kinds(user)).isEmpty();
    }

    @Test
    void remakeMorning_shouldKeepTheOldMessage_whenTheNewOneCannotBeMade() {
        UUID user = activeUser();
        sleeps.createSleepLog(user, today, new BigDecimal("7.0"), 4);
        maker.makeDue(user, today.atTime(7, 0));
        var first = repository.findByCreatedByAndMessageDateAndKind(user, today, "morning").orElseThrow().getId();
        checkIns.createCheckIn(user, today, "06:30", 4, 2, "[fake-contextual-malformed]");

        maker.remakeMorning(user, today.atTime(7, 1));

        assertThat(repository.findByCreatedByAndMessageDateAndKind(user, today, "morning").orElseThrow().getId())
            .isEqualTo(first);
    }

    /** At most two corrections a day are paid for, and none once the morning is over. */
    @Test
    void remakeMorning_shouldStop_afterTwoCorrectionsAndAfterTheMorning() {
        UUID user = activeUser();
        sleeps.createSleepLog(user, today, new BigDecimal("7.0"), 4);
        maker.makeDue(user, today.atTime(7, 0));
        int before = fake.feedSmartCallCount();

        maker.remakeMorning(user, today.atTime(13, 0));
        assertThat(fake.feedSmartCallCount() - before).isZero();

        maker.remakeMorning(user, today.atTime(7, 1));
        maker.remakeMorning(user, today.atTime(7, 2));
        maker.remakeMorning(user, today.atTime(7, 3));
        assertThat(fake.feedSmartCallCount() - before).isEqualTo(2);
        assertThat(kinds(user)).containsExactly("morning");
    }

    @Test
    void makeDue_shouldStillWrite_whenOnlyTheDaysBriefShowsHeUsesTheApp() {
        UUID user = users.createUser().getId();
        briefs.createBrief(user, today, "{\"brief\":[{\"text\":\"Nyugodt nap.\"}]}", "h");

        maker.makeDue(user, today.atTime(12, 30));

        assertThat(kinds(user)).containsExactly("midday");
    }

    @Test
    void makeDue_shouldStaySilent_whenTheAccountIsIdle() {
        UUID user = users.createUser().getId();
        int before = fake.feedSmartCallCount();

        maker.makeDue(user, today.atTime(12, 30));

        assertThat(kinds(user)).isEmpty();
        assertThat(fake.feedSmartCallCount()).isEqualTo(before);
    }

    @Test
    void prompt_shouldCarryWhatHeAlreadyRead_andForbidSayingItAgain() {
        UUID user = activeUser();
        briefs.createBrief(user, today, "{\"brief\":[{\"text\":\"ELIGAZITAS_MONDAT\"}],"
            + "\"tonightTip\":\"ESTI_TIPP\",\"nextMealTip\":\"ETKEZES_TIPP\"}", "h");
        reviews.dayReview(user, today.minusDays(1), "h", Instant.now()); // „Szolid nap volt, tartsd a ritmust."
        messages.createMessage(user, today, "morning", "Reggel", List.of("REGGELI_GONDOLAT"));

        maker.makeDue(user, today.atTime(12, 30));

        assertThat(fake.lastUserMessage()).contains(FindingShelf.SAID_HEADER)
            .contains("ELIGAZITAS_MONDAT", "ESTI_TIPP", "ETKEZES_TIPP", "Szolid nap volt, tartsd a ritmust.");
        String said = fake.lastUserMessage().substring(fake.lastUserMessage().indexOf(FindingShelf.SAID_HEADER));
        assertThat(said).contains("REGGELI_GONDOLAT");
        for (String kind : List.of("morning", "midday", "evening")) {
            assertThat(FeedMessagePrompts.task(kind)).contains("már olvasta").contains("\"lead\"")
                .contains("azt ne kérdezd meg újra").contains("a te észrevételeid")
                .contains("\"eyebrow\"").contains("Soha ne a nap vagy a napszak neve");
        }
        assertThat(FeedMessagePrompts.task("sleep")).doesNotContain("\"lead\"");
        assertThat(FeedGenerationService.SYSTEM_PROMPT).contains("Atlas vagy").doesNotContain("Mezo vagy");
    }

    @Test
    void lead_shouldBeStored_whenItFitsTheCard() {
        UUID user = activeUser();
        script(user, "{\"eyebrow\":\"Dél\",\"lead\":\"Ma délután jön a neheze.\",\"body\":[\"Szöveg.\"],\"sourceRefs\":[]}");

        maker.makeDue(user, today.atTime(12, 30));

        assertThat(repository.findByCreatedByAndMessageDateAndKind(user, today, "midday"))
            .hasValueSatisfying(m -> assertThat(m.getContent().lead()).isEqualTo("Ma délután jön a neheze."));
    }

    @Test
    void lead_shouldBeLeftOut_whenItDoesNotFitTheCard() {
        var mapper = new tools.jackson.databind.ObjectMapper();
        assertThat(FeedGenerationService.lead(mapper.readTree("{\"lead\":\" " + "x".repeat(100) + " \"}"))).hasSize(100);
        assertThat(FeedGenerationService.lead(mapper.readTree("{\"lead\":\"" + "x".repeat(101) + "\"}"))).isNull();
        assertThat(FeedGenerationService.lead(mapper.readTree("{\"lead\":\"  \"}"))).isNull();
        assertThat(FeedGenerationService.lead(mapper.readTree("{\"lead\":7}"))).isNull();
        assertThat(FeedGenerationService.lead(mapper.readTree("{}"))).isNull();
    }
}
