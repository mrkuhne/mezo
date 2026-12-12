package io.mrkuhne.mezo.feature.atlas.chain;

import static io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.DAY;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDashboardDecision;
import io.mrkuhne.mezo.api.dto.AtlasDashboardRationale;
import io.mrkuhne.mezo.api.dto.AtlasReviewStoryboard;
import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasEventEntity;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig;
import io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.MutableClock;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

/**
 * Cross-feature chain over the shared event log (brief §17): building the review of a COMPLETED week records one
 * {@code review_ready} event, the dashboard decision points at it with the same event id as its evidence, and marking
 * the event seen takes the pointer away. Deterministic end to end: one fixed clock, synthetic data, no model.
 */
@Import(AtlasLivingClockConfig.class)
class AtlasChainReviewToDashboardIT extends ApiIntegrationTest {

    private static final LocalDate WEEK = DAY.minusDays(7); // DAY is a Monday, so this is the Monday before

    @Autowired private MutableClock clock;
    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private SleepLogPopulator sleepLogs;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private DailyMetricPopulator dailyMetrics;
    @Autowired private AtlasEventService events;

    @AfterEach
    void resetClock() {
        clock.reset();
    }

    private static List<String> codes(AtlasDashboardDecision d) {
        return d.getRationale().stream().map(AtlasDashboardRationale::getCode).toList();
    }

    @Test
    void testDashboard_shouldPointAtTheReview_whenACompletedWeekWasBuilt_untilTheEventIsSeen() {
        clock.set(DAY, 9, 0);
        UUID owner = appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
        HttpHeaders auth = ownerAuthHeaders();
        for (int i = 0; i < 7; i++) {
            sleepLogs.createSleepLog(owner, WEEK.plusDays(i), new BigDecimal("7.5"), 4);
            final int mood = 3 + (i % 2);
            checkIns.createCheckIn(owner, WEEK.plusDays(i), "08:00", e -> e.setMood(mood));
            dailyMetrics.createDay(owner, WEEK.plusDays(i), 8000, 52 + i % 2);
        }
        assertThat(codes(getForBody("/api/atlas/dashboard-decision", auth, HttpStatus.OK, AtlasDashboardDecision.class)))
            .doesNotContain("review_ready");

        AtlasReviewStoryboard story = getForBody("/api/atlas/reviews/storyboard?kind=week&from=" + WEEK, auth, HttpStatus.OK,
            AtlasReviewStoryboard.class);
        assertThat(story.getScenes()).isNotEmpty();

        List<AtlasEventEntity> ready = events.recent(owner, Set.of(AtlasEventService.REVIEW_READY), Instant.EPOCH,
            clock.instant().plusSeconds(60));
        assertThat(ready).hasSize(1);
        UUID eventId = ready.getFirst().getId();
        assertThat(ready.getFirst().getObjectId()).isEqualTo(story.getId());

        AtlasDashboardDecision during = getForBody("/api/atlas/dashboard-decision", auth, HttpStatus.OK,
            AtlasDashboardDecision.class);
        assertThat(codes(during)).contains("review_ready");
        assertThat(during.getEvidenceRefs()).anyMatch(e -> ("event:" + eventId).equals(e.getId()));

        exchangeForBody(HttpMethod.POST, "/api/atlas/events/" + eventId + "/seen", null, auth, HttpStatus.NO_CONTENT, String.class);
        assertThat(codes(getForBody("/api/atlas/dashboard-decision", auth, HttpStatus.OK, AtlasDashboardDecision.class)))
            .doesNotContain("review_ready");
    }
}
