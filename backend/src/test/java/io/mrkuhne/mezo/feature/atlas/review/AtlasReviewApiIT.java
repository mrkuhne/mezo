package io.mrkuhne.mezo.feature.atlas.review;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasReviewPeriodList;
import io.mrkuhne.mezo.api.dto.AtlasReviewScene;
import io.mrkuhne.mezo.api.dto.AtlasReviewStoryboard;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.review.repository.ReviewStoryboardRepository;
import io.mrkuhne.mezo.feature.atlas.review.service.ReviewSeriesReader;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.entity.LearningPauseEntity;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.auth.repository.LearningPauseRepository;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.MetricSeriesService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

/**
 * The review storyboard over HTTP, clock pinned to Monday 2026-12-14 07:00 (Europe/Budapest): the last completed week
 * is 2026-12-07..13, the week before it 2026-11-30..12-06. Numbers are compared with the source service.
 */
@Import(AtlasReviewApiIT.PinnedClockConfig.class)
@org.springframework.test.context.TestPropertySource(properties = "mezo.feature.atlas-narration.enabled=false")
class AtlasReviewApiIT extends ApiIntegrationTest {

    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final LocalDate TODAY = LocalDate.of(2026, 12, 14);
    private static final LocalDate WEEK = LocalDate.of(2026, 12, 7);
    private static final LocalDate PREV_WEEK = LocalDate.of(2026, 11, 30);
    private static final String URL = "/api/atlas/reviews/storyboard?kind=week&from=2026-12-07";

    @TestConfiguration
    static class PinnedClockConfig {
        @Bean
        Clock atlasReviewTestClock() {
            return Clock.fixed(TODAY.atTime(7, 0).atZone(BUD).toInstant(), BUD);
        }
    }

    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private SleepLogPopulator sleepLogs;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private DailyMetricPopulator dailyMetrics;
    @Autowired private MetricSeriesService series;
    @Autowired private ReviewStoryboardRepository storyboards;
    @Autowired private AtlasEventService events;
    @Autowired private AtlasDataUseService dataUse;
    @Autowired private LearningPauseRepository pauses;
    @Autowired private ReviewSeriesReader reader;
    @Autowired private org.springframework.beans.factory.ObjectProvider<io.mrkuhne.mezo.feature.atlas.review.service.ReviewNarrationService> narration;

    private UUID owner() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    /** A populated week: sleep and mood and resting pulse on every day, the week before worse. */
    private void seedWeeks(UUID owner) {
        for (int i = 0; i < 7; i++) {
            sleepLogs.createSleepLog(owner, WEEK.plusDays(i), new BigDecimal("7.5"), 4);
            sleepLogs.createSleepLog(owner, PREV_WEEK.plusDays(i), new BigDecimal("6.0"), 3);
            final int mood = 3 + (i % 2);
            checkIns.createCheckIn(owner, WEEK.plusDays(i), "08:00", e -> e.setMood(mood));
            checkIns.createCheckIn(owner, PREV_WEEK.plusDays(i), "08:00", e -> e.setMood(2));
            dailyMetrics.createDay(owner, WEEK.plusDays(i), 8000, 52 + i % 2);
            dailyMetrics.createDay(owner, PREV_WEEK.plusDays(i), 8000, 58);
        }
    }

    private AtlasReviewStoryboard week(HttpHeaders auth) {
        return getForBody(URL, auth, HttpStatus.OK, AtlasReviewStoryboard.class);
    }

    private static List<String> kinds(AtlasReviewStoryboard s) {
        return s.getScenes().stream().map(AtlasReviewScene::getKind).toList();
    }

    private static AtlasReviewScene scene(AtlasReviewStoryboard s, String kind) {
        return s.getScenes().stream().filter(x -> kind.equals(x.getKind())).findFirst().orElseThrow();
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Object> metricPayload(AtlasReviewScene scene, String metric) {
        for (AtlasBlock block : scene.getBlocks()) {
            Object metrics = block.getPayload().get("metrics");
            if (metrics instanceof List<?> list) {
                for (Object o : list) {
                    if (o instanceof Map<?, ?> m && metric.equals(m.get("metric"))) {
                        return (Map<String, Object>) m;
                    }
                }
            }
        }
        return null;
    }

    @Test
    void testStoryboard_shouldReturn401_whenNotAuthenticated() {
        assertThat(exchangeForResponse(HttpMethod.GET, URL, null, new HttpHeaders()).getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(exchangeForResponse(HttpMethod.POST, "/api/atlas/reviews/storyboard/refresh?kind=week", null, new HttpHeaders()).getStatusCode())
            .isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(exchangeForResponse(HttpMethod.GET, "/api/atlas/reviews/periods", null, new HttpHeaders()).getStatusCode())
            .isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void testStoryboard_shouldBuildTheWeekScenesInOrder_whenTheWeekHasData() {
        seedWeeks(owner());

        AtlasReviewStoryboard s = week(ownerAuthHeaders());

        assertThat(s.getKind()).isEqualTo("week");
        assertThat(s.getPeriodState()).isEqualTo("completed");
        assertThat(s.getPeriod().getFrom()).isEqualTo(WEEK);
        assertThat(s.getPeriod().getTo()).isEqualTo(WEEK.plusDays(6));
        assertThat(s.getComparedWith().getFrom()).isEqualTo(PREV_WEEK);
        assertThat(kinds(s)).containsSubsequence("opening_summary", "key_metrics", "trend_comparison", "next_actions");
        assertThat(kinds(s)).doesNotContain("experiment_results", "milestones", "discoveries");
        assertThat(s.getNarrativeSource()).isEqualTo("computed");
        assertThat(s.getScenes()).allSatisfy(x -> {
            assertThat(x.getNarrative()).isNotBlank().doesNotContain("Mezo");
            assertThat(x.getNarrativeSource()).isEqualTo("computed");
        });
        assertThat(s.getTitle()).isNotBlank();
        assertThat(s.getSuggestedActions()).isNotEmpty();
    }

    @Test
    void testStoryboard_shouldCarryTheSameNumbersAsTheSourceService() {
        UUID owner = owner();
        seedWeeks(owner);
        Map<LocalDate, Double> sleep = series.series(owner, MetricKey.SLEEP_DURATION_H, WEEK, WEEK.plusDays(6));
        double mean = sleep.values().stream().mapToDouble(Double::doubleValue).average().orElseThrow();

        AtlasReviewStoryboard s = week(ownerAuthHeaders());

        Map<String, Object> metric = metricPayload(scene(s, "key_metrics"), MetricKey.SLEEP_DURATION_H.name());
        assertThat(metric).isNotNull();
        @SuppressWarnings("unchecked")
        Map<String, Object> value = (Map<String, Object>) metric.get("value");
        assertThat(new BigDecimal(value.get("value").toString()).doubleValue()).isCloseTo(mean, org.assertj.core.data.Offset.offset(0.06));
        assertThat(((Number) metric.get("sampleSize")).intValue()).isEqualTo(sleep.size());
        assertThat(scene(s, "key_metrics").getNarrative()).contains("7,5");
    }

    @Test
    void testStoryboard_shouldReturnAShortValidStoryboard_whenThePeriodIsEmpty() {
        AtlasReviewStoryboard s = week(ownerAuthHeaders());

        assertThat(kinds(s)).containsExactly("opening_summary", "next_actions");
        assertThat(scene(s, "opening_summary").getNarrative()).isNotBlank();
        assertThat(s.getUncertainty()).isNotNull();
    }

    @Test
    void testStoryboard_shouldDropScenesThePeriodCannotSupport_whenOnlyTwoDaysAreLogged() {
        UUID owner = owner();
        sleepLogs.createSleepLog(owner, WEEK, new BigDecimal("7.0"), 4);
        sleepLogs.createSleepLog(owner, WEEK.plusDays(1), new BigDecimal("7.2"), 4);

        AtlasReviewStoryboard s = week(ownerAuthHeaders());

        assertThat(kinds(s)).doesNotContain("trend_comparison", "milestones", "reflection");
        assertThat(kinds(s)).contains("opening_summary");
    }

    @Test
    void testStoryboard_shouldFollowTheOwnersCalendarForMonthYearAndCustom() {
        seedWeeks(owner());
        HttpHeaders auth = ownerAuthHeaders();

        AtlasReviewStoryboard month = getForBody("/api/atlas/reviews/storyboard?kind=month&from=2026-12-03", auth, HttpStatus.OK, AtlasReviewStoryboard.class);
        AtlasReviewStoryboard year = getForBody("/api/atlas/reviews/storyboard?kind=year&from=2025-05-05", auth, HttpStatus.OK, AtlasReviewStoryboard.class);
        AtlasReviewStoryboard custom = getForBody("/api/atlas/reviews/storyboard?kind=custom&from=2026-12-01&to=2026-12-13", auth, HttpStatus.OK, AtlasReviewStoryboard.class);

        assertThat(month.getPeriod().getFrom()).isEqualTo(LocalDate.of(2026, 12, 1));
        assertThat(month.getPeriod().getTo()).isEqualTo(LocalDate.of(2026, 12, 31));
        assertThat(month.getPeriodState()).isEqualTo("running");
        assertThat(year.getPeriod().getFrom()).isEqualTo(LocalDate.of(2025, 1, 1));
        assertThat(year.getPeriod().getTo()).isEqualTo(LocalDate.of(2025, 12, 31));
        assertThat(custom.getPeriod().getFrom()).isEqualTo(LocalDate.of(2026, 12, 1));
        assertThat(custom.getPeriod().getTo()).isEqualTo(LocalDate.of(2026, 12, 13));
        assertThat(custom.getComparedWith().getTo()).isEqualTo(LocalDate.of(2026, 11, 30));
    }

    @Test
    void testStoryboard_shouldRejectBadRanges() {
        HttpHeaders auth = ownerAuthHeaders();

        getForBody("/api/atlas/reviews/storyboard?kind=custom&from=2026-12-01&to=2026-12-02", auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/reviews/storyboard?kind=custom&from=2025-01-01&to=2026-06-01", auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/reviews/storyboard?kind=custom&from=2026-12-01", auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/reviews/storyboard?kind=decade", auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/reviews/storyboard?kind=week&from=2027-03-01", auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testStoryboard_shouldStoreACompletedPeriodOnceAndReuseItWhileTheDataIsUnchanged() {
        seedWeeks(owner());
        HttpHeaders auth = ownerAuthHeaders();

        AtlasReviewStoryboard first = week(auth);
        AtlasReviewStoryboard second = week(auth);

        assertThat(storyboards.count()).isEqualTo(1);
        assertThat(second.getId()).isEqualTo(first.getId());
        assertThat(second.getScenes()).hasSameSizeAs(first.getScenes());
    }

    @Test
    void testStoryboard_shouldRecomputeTheStoredOne_whenANewLogChangesThePeriod() {
        UUID owner = owner();
        seedWeeks(owner);
        HttpHeaders auth = ownerAuthHeaders();
        AtlasReviewStoryboard before = week(auth);

        sleepLogs.createSleepLog(owner, WEEK.minusDays(14), new BigDecimal("9.0"), 4); // outside both periods: no change
        assertThat(week(auth).getId()).isEqualTo(before.getId());
        checkIns.createCheckIn(owner, WEEK.plusDays(2), "21:00", e -> e.setMood(5));
        AtlasReviewStoryboard after = week(auth);

        assertThat(storyboards.count()).isEqualTo(1);
        assertThat(after.getId()).isEqualTo(before.getId());
        Object moodBefore = metricPayload(scene(before, "key_metrics"), "CHECKIN_MOOD").get("value");
        Object moodAfter = metricPayload(scene(after, "key_metrics"), "CHECKIN_MOOD").get("value");
        assertThat(moodAfter).isNotEqualTo(moodBefore);
    }

    @Test
    void testRefresh_shouldRecomputeAndKeepOneStoredRow() {
        seedWeeks(owner());
        HttpHeaders auth = ownerAuthHeaders();
        AtlasReviewStoryboard first = week(auth);

        AtlasReviewStoryboard refreshed = postForBody("/api/atlas/reviews/storyboard/refresh?kind=week&from=2026-12-07", null, auth,
            HttpStatus.OK, AtlasReviewStoryboard.class);

        assertThat(refreshed.getId()).isEqualTo(first.getId());
        assertThat(storyboards.count()).isEqualTo(1);
    }

    @Test
    void testStoryboard_shouldNeverStoreARunningPeriod() {
        seedWeeks(owner());
        sleepLogs.createSleepLog(owner(), TODAY, new BigDecimal("7.0"), 4);

        AtlasReviewStoryboard running = getForBody("/api/atlas/reviews/storyboard?kind=week&from=2026-12-14", ownerAuthHeaders(),
            HttpStatus.OK, AtlasReviewStoryboard.class);

        assertThat(running.getPeriodState()).isEqualTo("running");
        assertThat(storyboards.count()).isZero();
        assertThat(events.recent(owner(), Set.of(AtlasEventService.REVIEW_READY), Instant.EPOCH, Instant.parse("2027-01-01T00:00:00Z"))).isEmpty();
    }

    @Test
    void testStoryboard_shouldRecordReviewReadyOnlyOnTheFirstBuild() {
        UUID owner = owner();
        seedWeeks(owner);
        HttpHeaders auth = ownerAuthHeaders();

        week(auth);
        week(auth);
        postForBody("/api/atlas/reviews/storyboard/refresh?kind=week&from=2026-12-07", null, auth, HttpStatus.OK, AtlasReviewStoryboard.class);

        var ready = events.recent(owner, Set.of(AtlasEventService.REVIEW_READY), Instant.EPOCH, Instant.parse("2027-01-01T00:00:00Z"));
        assertThat(ready).hasSize(1);
        assertThat(ready.getFirst().getPayload()).containsEntry("kind", "week");
    }

    @Test
    void testStoryboard_shouldLeaveOutADomainTheOwnerSwitchedOff() {
        UUID owner = owner();
        seedWeeks(owner);
        dataUse.set(owner, Map.of("sleep", false));

        AtlasReviewStoryboard s = week(ownerAuthHeaders());

        assertThat(metricPayload(scene(s, "key_metrics"), MetricKey.SLEEP_DURATION_H.name())).isNull();
        assertThat(metricPayload(scene(s, "key_metrics"), "CHECKIN_MOOD")).isNotNull();
        assertThat(s.getUncertainty().getNote()).isNotBlank();
    }

    @Test
    void testStoryboard_shouldExcludeDaysOfALearningPause() {
        UUID owner = owner();
        seedWeeks(owner);
        LearningPauseEntity pause = new LearningPauseEntity();
        pause.setCreatedBy(owner);
        pause.setStartedAt(WEEK.plusDays(1).atStartOfDay(BUD).toInstant());
        pause.setEndedAt(WEEK.plusDays(3).atStartOfDay(BUD).toInstant());
        pause.setDurationChoice("UNTIL_RESUMED");
        pauses.saveAndFlush(pause);

        AtlasReviewStoryboard s = week(ownerAuthHeaders());

        Map<String, Object> sleep = metricPayload(scene(s, "key_metrics"), MetricKey.SLEEP_DURATION_H.name());
        assertThat(((Number) sleep.get("sampleSize")).intValue()).isEqualTo(5);
        assertThat(s.getUncertainty().getNote()).isNotBlank();
    }

    @Test
    void testNarration_shouldNotExist_whenTheNarrationSwitchIsOff() {
        seedWeeks(owner());

        AtlasReviewStoryboard s = week(ownerAuthHeaders());

        assertThat(narration.getIfAvailable()).isNull();
        assertThat(s.getNarrativeSource()).isEqualTo("computed");
    }

    @Test
    void testStoryboard_shouldReadTheYearInABoundedNumberOfSeriesReads() {
        UUID owner = owner();
        seedWeeks(owner);
        long before = reader.reads();

        getForBody("/api/atlas/reviews/storyboard?kind=year&from=2026-01-01", ownerAuthHeaders(), HttpStatus.OK, AtlasReviewStoryboard.class);

        assertThat(reader.reads() - before).isLessThanOrEqualTo(40);
    }

    @Test
    void testPeriods_shouldListOnlyPeriodsWithEnoughData() {
        seedWeeks(owner());

        AtlasReviewPeriodList list = getForBody("/api/atlas/reviews/periods", ownerAuthHeaders(), HttpStatus.OK, AtlasReviewPeriodList.class);

        assertThat(list.getPeriods()).anySatisfy(p -> {
            assertThat(p.getKind()).isEqualTo("week");
            assertThat(p.getFrom()).isEqualTo(WEEK);
            assertThat(p.getDaysWithData()).isEqualTo(7);
        });
        assertThat(list.getPeriods()).noneSatisfy(p -> assertThat(p.getFrom()).isEqualTo(LocalDate.of(2026, 10, 5)));
    }

    @Test
    void testStoryboard_shouldNotLeakAnotherOwnersDataOrStoryboard() {
        seedWeeks(owner());
        HttpHeaders ownerAuth = ownerAuthHeaders();
        AtlasReviewStoryboard mine = week(ownerAuth);
        RegisteredUser other = registerUser("Review B");

        AtlasReviewStoryboard theirs = week(other.headers());

        assertThat(theirs.getId()).isNotEqualTo(mine.getId());
        assertThat(kinds(theirs)).containsExactly("opening_summary", "next_actions");
        assertThat(getForBody("/api/atlas/reviews/periods", other.headers(), HttpStatus.OK, AtlasReviewPeriodList.class).getPeriods()).isEmpty();
    }
}
