package io.mrkuhne.mezo.feature.proactive.service;

import static java.util.concurrent.TimeUnit.SECONDS;
import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.api.dto.IngestResult;
import io.mrkuhne.mezo.api.dto.LogSleepRequest;
import io.mrkuhne.mezo.api.dto.SleepLogResponse;
import io.mrkuhne.mezo.api.dto.SleepNightBatchRequest;
import io.mrkuhne.mezo.api.dto.SleepNightIn;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * The night reaching the server makes the morning message (mezo-r36n9.574). The listener reads the real clock, so this
 * class opens the morning window to the whole day.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.contextual-feed.enabled=true",
    "mezo.techcore.cron.feed-job.enabled=true",
    "mezo.proactive.feed.night-delay-seconds=0",
    "mezo.proactive.feed.morning-from=00:00",
    "mezo.proactive.feed.midday-from=23:59",
    "mezo.proactive.feed.midday-until=23:59",
    "mezo.proactive.feed.evening-from=23:59",
    "mezo.proactive.feed.evening-until=23:59"
})
class NightArrivesIT extends ApiIntegrationTest {

    @Autowired private CompanionMessageRepository repository;
    @Autowired private AppUserRepository accounts;

    /** A registered account counts from its first run through the app, like for every job. */
    private RegisteredUser onboarded(String label) {
        RegisteredUser user = registerUser(label);
        var account = accounts.findById(user.id()).orElseThrow();
        account.setOnboardedAt(Instant.now());
        accounts.saveAndFlush(account);
        return user;
    }

    private void logNight(RegisteredUser user, LocalDate date) {
        postForBody("/api/biometrics/sleep", LogSleepRequest.builder().date(date)
            .durationH(new BigDecimal("7.50")).quality(4).build(),
            user.headers(), HttpStatus.CREATED, SleepLogResponse.class);
    }

    @Test
    void nightLogged_shouldMakeTheMorningMessage_whenItIsTonights() {
        RegisteredUser user = onboarded("Night Arrives");

        logNight(user, LocalDate.now());

        await().atMost(10, SECONDS).untilAsserted(() -> assertThat(repository
            .findByCreatedByAndMessageDateAndKind(user.id(), LocalDate.now(), "morning")).isPresent());
    }

    private void ringSends(RegisteredUser user, String hours) {
        LocalDate today = LocalDate.now();
        postForBody("/api/wearable/sleep-nights", new SleepNightBatchRequest().nights(List.of(new SleepNightIn()
            .externalId("hk-night-" + today).date(today).bedtime("00:35").wakeup("07:10")
            .durationH(new BigDecimal(hours)))), user.headers(), HttpStatus.OK, IngestResult.class);
    }

    private CompanionMessageEntity morning(RegisteredUser user) {
        return repository.findByCreatedByAndMessageDateAndKind(user.id(), LocalDate.now(), "morning").orElse(null);
    }

    /** The message was made from the ring's first, wrong version of the night (mezo-r36n9.595). */
    @Test
    void nightCorrected_shouldWriteTheMorningMessageAgain_onceAndInPlaceOfTheOldOne() {
        RegisteredUser user = onboarded("Corrected Night");
        ringSends(user, "4.10");
        await().atMost(10, SECONDS).untilAsserted(() -> assertThat(morning(user)).isNotNull());
        var first = morning(user).getId();

        ringSends(user, "6.18");

        await().atMost(10, SECONDS).untilAsserted(() -> assertThat(morning(user).getId()).isNotEqualTo(first));
        assertThat(repository.findByCreatedByAndMessageDateOrderByGeneratedAtAsc(user.id(), LocalDate.now()))
            .filteredOn(m -> "morning".equals(m.getKind())).hasSize(1);
    }

    @Test
    void nightLogged_shouldMakeNothing_whenItIsAnEarlierNight() throws InterruptedException {
        RegisteredUser user = onboarded("Old Night");

        logNight(user, LocalDate.now().minusDays(1));

        Thread.sleep(1000); // grace period for the async listener to (not) fire
        assertThat(repository.findByCreatedByAndMessageDateAndKind(user.id(), LocalDate.now(), "morning")).isEmpty();
    }
}
