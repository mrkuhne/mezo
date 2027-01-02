package io.mrkuhne.mezo.feature.boop;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doReturn;

import io.mrkuhne.mezo.feature.boop.entity.BoopNightReviewEntity;
import io.mrkuhne.mezo.feature.boop.repository.BoopNightReviewRepository;
import io.mrkuhne.mezo.feature.boop.service.BoopNightService;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/** mezo-r36n9.626: a request that looked just before the first write was stored does not pay for a second one. */
@ActiveProfiles("companion-fake")
class BoopNightWrittenOnceIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.parse("2026-11-10");
    private static final Instant NOW = Instant.parse("2026-11-10T07:30:00Z");

    @Autowired private BoopNightService service;
    @Autowired private FakeCompanionLlm fakeLlm;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private SleepLogPopulator sleepLogs;
    @MockitoSpyBean private BoopNightReviewRepository reviews;

    @Test
    void testPrepare_shouldNotWriteAgain_whenTheFirstWriteEndedAfterTheLook() {
        fakeLlm.scriptBoopNight();
        UUID user = databasePopulator.populateUser("night-once@test.local");
        sleepLogs.createTrackerSleepLog(user, DAY, "00:35", "06:50", new BigDecimal("5.83"), null, null,
            375, 25, 200, 85, 65, null, "apple_health", null, null);
        service.prepare(user, DAY, NOW).join();
        assertThat(fakeLlm.boopNightCallCount()).isEqualTo(1);

        Optional<BoopNightReviewEntity> stored = reviews.findByCreatedByAndDate(user, DAY);
        assertThat(stored).isPresent();
        doReturn(Optional.empty()).doReturn(stored).when(reviews).findByCreatedByAndDate(eq(user), any());
        service.prepare(user, DAY, NOW).join();

        assertThat(fakeLlm.boopNightCallCount()).isEqualTo(1);
    }
}
