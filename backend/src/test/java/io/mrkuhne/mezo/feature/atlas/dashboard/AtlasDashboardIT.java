package io.mrkuhne.mezo.feature.atlas.dashboard;

import static io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.BUDAPEST;
import static io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.DAY;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.AtlasDashboardDecision;
import io.mrkuhne.mezo.api.dto.AtlasDashboardRationale;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.dashboard.service.DashboardDecisionService;
import io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig;
import io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.MutableClock;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.RitualPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;

/** The dashboard decision over real data and a pinned clock (Europe/Budapest, Monday 2026-12-14). */
@Import(AtlasLivingClockConfig.class)
class AtlasDashboardIT extends AbstractIntegrationTest {

    private static final List<String> DEFAULT_ORDER =
        List.of("problem", "message", "learning", "day", "habits", "routine", "experts", "timeline");

    @Autowired private DashboardDecisionService service;
    @Autowired private AtlasEventService events;
    @Autowired private MutableClock clock;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private SleepLogPopulator sleepPopulator;
    @Autowired private MealPopulator mealPopulator;
    @Autowired private RitualPopulator ritualPopulator;
    @Autowired private RecoveryPeriodPopulator recoveryPopulator;
    @Autowired private JdbcTemplate jdbc;

    @AfterEach
    void resetClock() {
        clock.reset();
    }

    private UUID user(String label) {
        return databasePopulator.populateUser("atlas-dash-" + label + "@test.local");
    }

    private void now(int hour, int minute) {
        clock.set(DAY, hour, minute);
    }

    private static Instant local(int hour, int minute) {
        return DAY.atTime(hour, minute).atZone(BUDAPEST).toInstant();
    }

    /** A day with nothing missing, so only the rules under test can fire: a night, a meal and the morning check-ins. */
    private UUID settledUser(String label) {
        UUID owner = user(label);
        sleepPopulator.createSleepLog(owner, DAY, new BigDecimal("7.5"), 8);
        mealPopulator.createBareMealAt(owner, DAY, "breakfast", LocalTime.of(8, 0));
        checkInPopulator.createCheckIn(owner, DAY, "06:30", 6, 3, "ok");
        checkInPopulator.createCheckIn(owner, DAY, "10:00", 6, 3, "ok");
        return owner;
    }

    private static List<String> codes(AtlasDashboardDecision d) {
        return d.getRationale().stream().map(AtlasDashboardRationale::getCode).toList();
    }

    @Test
    void testDecision_shouldGiveTheDefaultOrderUntilTheNextTimeFlip_whenNothingApplies() {
        UUID owner = settledUser("default");
        trainPopulator.createSportEvent(owner, DAY, "19:00", 60);
        now(11, 20);

        AtlasDashboardDecision d = service.decide(owner, null);

        assertThat(d.getSectionOrder()).containsExactlyElementsOf(DEFAULT_ORDER);
        assertThat(d.getPersonalised()).isTrue();
        assertThat(d.getPrimaryCta()).isNull();
        assertThat(d.getHighlightedModules()).isEmpty();
        assertThat(codes(d)).containsExactly("default_order");
        assertThat(d.getUrgency()).isEqualTo("none");
        assertThat(d.getSuggestedContext()).isEqualTo("steady");
        // the next time-only flip is 14:00 (afternoon, the 14:00 check-in slot, meals threshold), before the 18:00 phase
        assertThat(d.getExpiresAt().toInstant()).isEqualTo(local(14, 0));
        assertThat(d.getComputedAt().toInstant()).isEqualTo(local(11, 20));
    }

    @Test
    void testDecision_shouldHighlightTheDayAndOfferTheWorkout_whenAWindowIsSoonAndKeepTheIdWithinTheSlot() {
        UUID owner = settledUser("soon");
        trainPopulator.createSportEvent(owner, DAY, "09:30", 60);
        now(8, 30);

        AtlasDashboardDecision first = service.decide(owner, null);
        now(8, 40);
        AtlasDashboardDecision second = service.decide(owner, null);

        assertThat(first.getHighlightedModules()).containsExactly("day");
        assertThat(first.getPrimaryCta().getKind()).isEqualTo("start_workout");
        assertThat(first.getUrgency()).isEqualTo("medium");
        assertThat(first.getSectionOrder()).containsExactlyElementsOf(DEFAULT_ORDER);
        assertThat(second.getDecisionId()).isEqualTo(first.getDecisionId());
        assertThat(second.getSectionOrder()).isEqualTo(first.getSectionOrder());
        assertThat(first.getExpiresAt().toInstant()).isEqualTo(local(9, 30)); // the window starts: the rule's last flip before 10:00
    }

    @Test
    void testDecision_shouldOfferTheCheckin_whenTheSlotIsDueAndNotAnswered() {
        UUID owner = user("checkin");
        sleepPopulator.createSleepLog(owner, DAY, new BigDecimal("7.5"), 8);
        mealPopulator.createBareMealAt(owner, DAY, "breakfast", LocalTime.of(8, 0));
        now(7, 0);

        AtlasDashboardDecision d = service.decide(owner, null);

        assertThat(d.getPrimaryCta().getKind()).isEqualTo("open_checkin");
        assertThat(d.getSuggestedContext()).isEqualTo("checkin_due");
        assertThat(codes(d)).contains("checkin_due");
    }

    @Test
    void testDecision_shouldNameTheMissingSignals_whenSleepAndMealsAreMissing() {
        UUID owner = user("missing");
        checkInPopulator.createCheckIn(owner, DAY, "10:00", 6, 3, "ok");
        now(14, 30);
        checkInPopulator.createCheckIn(owner, DAY, "14:00", 6, 3, "ok");

        AtlasDashboardDecision d = service.decide(owner, null);

        assertThat(d.getPrimaryCta().getKind()).isEqualTo("log_missing");
        assertThat(d.getPrimaryCta().getSignals()).containsExactly("sleep", "meals");
        assertThat(codes(d)).contains("data_missing");
    }

    @Test
    void testDecision_shouldChangeHighlightsButNotTheOrder_whenADiscoveryEventArrivesAndThenIsSeen() {
        UUID owner = settledUser("event");
        trainPopulator.createSportEvent(owner, DAY, "19:00", 60);
        now(11, 20);
        AtlasDashboardDecision before = service.decide(owner, null);

        UUID discovery = UUID.randomUUID();
        UUID eventId = events.record(owner, AtlasEventService.DISCOVERY_NEW, "discovery", discovery, local(11, 0),
            Map.of("title", "x"), "disc-1").orElseThrow();
        AtlasDashboardDecision during = service.decide(owner, null);
        events.markSeen(owner, eventId);
        AtlasDashboardDecision after = service.decide(owner, null);

        assertThat(during.getSectionOrder()).isEqualTo(before.getSectionOrder());
        assertThat(during.getHighlightedModules()).containsExactly("learning");
        assertThat(during.getPrimaryCta().getKind()).isEqualTo("open_discovery");
        assertThat(during.getPrimaryCta().getObjectId()).isEqualTo(discovery);
        assertThat(during.getEvidenceRefs()).anyMatch(e -> e.getId().equals("event:" + eventId));
        assertThat(during.getDecisionId()).isNotEqualTo(before.getDecisionId());
        assertThat(after.getDecisionId()).isEqualTo(before.getDecisionId());
        assertThat(after.getHighlightedModules()).isEmpty();
    }

    @Test
    void testDecision_shouldSurfaceAClosedExperimentAndAReadyReview() {
        UUID owner = settledUser("closed");
        trainPopulator.createSportEvent(owner, DAY, "19:00", 60);
        now(11, 20);
        UUID experiment = UUID.randomUUID();
        events.record(owner, AtlasEventService.EXPERIMENT_CLOSED, "experiment", experiment, local(11, 0), null, "exp-1");

        AtlasDashboardDecision d = service.decide(owner, null);
        assertThat(d.getPrimaryCta().getKind()).isEqualTo("open_experiment");
        assertThat(d.getPrimaryCta().getObjectId()).isEqualTo(experiment);
        assertThat(codes(d)).contains("experiment_closed");

        UUID review = UUID.randomUUID();
        UUID reviewEvent = events.record(owner, AtlasEventService.REVIEW_READY, "review", review, local(11, 10), null, "rev-1")
            .orElseThrow();
        AtlasDashboardDecision both = service.decide(owner, null);
        assertThat(both.getHighlightedModules()).containsExactly("learning"); // one module, one highlight
        assertThat(both.getPrimaryCta().getKind()).isEqualTo("open_experiment"); // priority: experiment before review
        events.markSeen(owner, events.since(owner, null, 10).stream()
            .filter(e -> e.getType().equals(AtlasEventService.EXPERIMENT_CLOSED)).findFirst().orElseThrow().getId());
        assertThat(service.decide(owner, null).getPrimaryCta().getKind()).isEqualTo("open_review");
        assertThat(reviewEvent).isNotNull();
    }

    @Test
    void testDecision_shouldIgnoreAnOldEvent_whenItIsOlderThanTheWindow() {
        UUID owner = settledUser("old");
        trainPopulator.createSportEvent(owner, DAY, "19:00", 60);
        now(11, 20);
        events.record(owner, AtlasEventService.DISCOVERY_NEW, "discovery", UUID.randomUUID(),
            local(11, 0).minusSeconds(8L * 24 * 3600), null, "old-1");

        assertThat(service.decide(owner, null).getHighlightedModules()).isEmpty();
    }

    @Test
    void testDecision_shouldHighlightTheRoutine_whenTheDayCloseStreakIsAMilestone() {
        UUID owner = settledUser("routine");
        trainPopulator.createSportEvent(owner, DAY, "19:00", 60);
        ritualPopulator.closedDay(owner, DAY.minusDays(3));
        ritualPopulator.closedDay(owner, DAY.minusDays(2));
        now(11, 20);
        assertThat(service.decide(owner, null).getHighlightedModules()).isEmpty(); // a streak of 2 is no milestone

        ritualPopulator.closedDay(owner, DAY.minusDays(1));
        AtlasDashboardDecision d = service.decide(owner, null); // yesterday closed: a streak of 3 ending yesterday

        assertThat(d.getHighlightedModules()).containsExactly("routine");
        assertThat(codes(d)).contains("routine_milestone");
        assertThat(d.getPrimaryCta()).isNull();
        assertThat(d.getEvidenceRefs()).anyMatch(e -> e.getId().startsWith("metric:RITUAL_CLOSED:"));
    }

    @Test
    void testDecision_shouldPutRecoveryFirst_whenTheDayHasNothingPlanned() {
        UUID owner = settledUser("rest");
        now(11, 20);

        AtlasDashboardDecision d = service.decide(owner, null);

        assertThat(d.getSectionOrder()).containsExactly("problem", "message", "day", "routine", "habits", "learning", "experts", "timeline");
        assertThat(codes(d)).contains("rest_day");
        assertThat(d.getSuggestedContext()).isEqualTo("rest_day");
    }

    @Test
    void testDecision_shouldChangeTheOrderOnlyAtThePhaseBoundary() {
        UUID owner = settledUser("phase");
        trainPopulator.createSportEvent(owner, DAY, "19:00", 60);
        checkInPopulator.createCheckIn(owner, DAY, "14:00", 6, 3, "ok");

        now(17, 59);
        AtlasDashboardDecision day = service.decide(owner, null);
        now(18, 0);
        AtlasDashboardDecision evening = service.decide(owner, null);

        assertThat(day.getSectionOrder()).containsExactlyElementsOf(DEFAULT_ORDER);
        assertThat(evening.getSectionOrder()).containsExactly("problem", "message", "routine", "day", "habits", "timeline", "learning", "experts");
        assertThat(codes(evening)).contains("wind_down");
        assertThat(day.getExpiresAt().toInstant()).isEqualTo(local(18, 0));
    }

    @Test
    void testDecision_shouldKeepItCalmAndOfferRecovery_whenARecoveryPeriodCoversTheDay() {
        UUID owner = settledUser("calm");
        recoveryPopulator.open(owner, Reason.ILLNESS, DAY.minusDays(1), RecoveryPeriodEntity.Estimate.FEW_DAYS);
        trainPopulator.createSportEvent(owner, DAY, "09:30", 60);
        events.record(owner, AtlasEventService.DISCOVERY_NEW, "discovery", UUID.randomUUID(), local(8, 0), null, "d-1");
        now(8, 45);

        AtlasDashboardDecision d = service.decide(owner, null);

        assertThat(d.getSectionOrder()).containsExactly("problem", "message", "day", "routine", "habits", "timeline");
        assertThat(d.getPrimaryCta().getKind()).isEqualTo("open_recovery");
        assertThat(d.getHighlightedModules()).doesNotContain("learning");
        assertThat(codes(d)).doesNotContain("workout_soon");
        assertThat(d.getUrgency()).isEqualTo("high");
        assertThat(d.getModules()).filteredOn(m -> !m.getVisible()).extracting(m -> m.getId())
            .containsExactlyInAnyOrder("learning", "experts");
    }

    @Test
    void testDecision_shouldKeepOnlyTheSafetyOffer_whenPersonalisationIsSwitchedOff() {
        UUID owner = settledUser("off");
        trainPopulator.createSportEvent(owner, DAY, "09:30", 60);
        now(8, 30);
        assertThat(service.personalised(owner)).isTrue();

        service.setPersonalised(owner, false);
        AtlasDashboardDecision off = service.decide(owner, null);

        assertThat(service.personalised(owner)).isFalse();
        assertThat(off.getPersonalised()).isFalse();
        assertThat(off.getSectionOrder()).containsExactlyElementsOf(DEFAULT_ORDER);
        assertThat(off.getHighlightedModules()).isEmpty();
        assertThat(off.getPrimaryCta()).isNull();
        assertThat(codes(off)).containsExactly("personalisation_off");

        recoveryPopulator.open(owner, Reason.ILLNESS, DAY.minusDays(1), RecoveryPeriodEntity.Estimate.FEW_DAYS);
        AtlasDashboardDecision safe = service.decide(owner, null);
        assertThat(safe.getPrimaryCta().getKind()).isEqualTo("open_recovery");
        assertThat(codes(safe)).contains("personalisation_off", "recovery_mode");

        service.setPersonalised(owner, true);
        assertThat(service.personalised(owner)).isTrue();
    }

    @Test
    void testDecision_shouldShowOnlyThatDaysModules_whenTheDateIsInThePast() {
        UUID owner = settledUser("past");
        now(11, 20);

        AtlasDashboardDecision d = service.decide(owner, DAY.minusDays(1));

        assertThat(d.getDate()).isEqualTo(DAY.minusDays(1));
        assertThat(d.getPersonalised()).isFalse();
        assertThat(d.getSectionOrder()).containsExactly("problem", "message", "day", "timeline");
        assertThat(codes(d)).containsExactly("past_day");
        assertThat(d.getPrimaryCta()).isNull();
        assertThat(d.getExpiresAt().toInstant()).isEqualTo(DAY.plusDays(1).atStartOfDay(BUDAPEST).toInstant());
    }

    @Test
    void testDecision_shouldReturn400_whenTheDateIsInTheFuture() {
        UUID owner = user("future");
        now(9, 0);

        assertThatThrownBy(() -> service.decide(owner, LocalDate.of(2026, 12, 15)))
            .isInstanceOfSatisfying(SystemRuntimeErrorException.class,
                e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
    }

    @Test
    void testDecision_shouldNotShowAnotherOwnersEventsOrOptOut_whenTwoOwnersAsk() {
        UUID a = settledUser("iso-a");
        UUID b = settledUser("iso-b");
        trainPopulator.createSportEvent(a, DAY, "19:00", 60);
        trainPopulator.createSportEvent(b, DAY, "19:00", 60);
        events.record(a, AtlasEventService.DISCOVERY_NEW, "discovery", UUID.randomUUID(), local(11, 0), null, "iso-d");
        service.setPersonalised(a, false);
        now(11, 20);

        AtlasDashboardDecision other = service.decide(b, null);

        assertThat(other.getPersonalised()).isTrue();
        assertThat(other.getHighlightedModules()).isEmpty();
        assertThat(other.getPrimaryCta()).isNull();
        assertThat(service.decide(a, null).getPersonalised()).isFalse();
    }

    @Test
    void testDecision_shouldNotCallAModel() {
        UUID owner = settledUser("nomodel");
        now(9, 0);
        Integer before = jdbc.queryForObject("select count(*) from llm_log_history", Integer.class);

        service.decide(owner, null);
        service.decide(owner, DAY.minusDays(1));

        assertThat(jdbc.queryForObject("select count(*) from llm_log_history", Integer.class)).isEqualTo(before);
    }
}
