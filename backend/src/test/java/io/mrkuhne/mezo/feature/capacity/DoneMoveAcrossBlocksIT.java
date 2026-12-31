package io.mrkuhne.mezo.feature.capacity;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.GymExerciseInput;
import io.mrkuhne.mezo.api.dto.GymScheduleSlotInput;
import io.mrkuhne.mezo.api.dto.WorkoutAsPlannedRequest;
import io.mrkuhne.mezo.feature.capacity.entity.AdjustmentState;
import io.mrkuhne.mezo.feature.capacity.entity.CapacityProposalEntity;
import io.mrkuhne.mezo.feature.capacity.mapper.CapacityAdjustmentMapper;
import io.mrkuhne.mezo.feature.capacity.repository.CapacityProposalRepository;
import io.mrkuhne.mezo.feature.capacity.repository.DayAdjustmentRepository;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentDraft;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.MoveSessionDay;
import io.mrkuhne.mezo.feature.capacity.service.DayAdjustmentService;
import io.mrkuhne.mezo.feature.season.service.AdherenceService;
import io.mrkuhne.mezo.feature.season.service.AdherenceService.DaySession;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.GymWeekChanged;
import io.mrkuhne.mezo.feature.train.port.TrainDayAdjustmentPort;
import io.mrkuhne.mezo.feature.train.service.BlockDays;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.GymScheduleService;
import io.mrkuhne.mezo.feature.train.service.MesocycleDiscardService;
import io.mrkuhne.mezo.feature.train.service.PlannedBlockStarter;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import io.mrkuhne.mezo.feature.train.service.TrainService;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService.Window;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.Clock;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;

/**
 * A done move of the old block never hides the new block's session (mezo-kpe9s). Every state is reached the way real
 * use reaches it: the move goes through the accept rules, the training through the catch-up, the block start through
 * {@link PlannedBlockStarter} (which settles the ledger). The clock is pinned inside the week of {@link #MON}, so the
 * result never depends on the weekday the test runs on. All values invented.
 */
@Import(DoneMoveAcrossBlocksIT.ClockConfig.class)
class DoneMoveAcrossBlocksIT extends AbstractIntegrationTest {

    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final LocalDate MON = LocalDate.of(2026, 11, 23);
    private static final LocalDate TUE = MON.plusDays(1);
    private static final LocalDate WED = MON.plusDays(2);
    private static final LocalDate THU = MON.plusDays(3);
    private static final LocalDate FRI = MON.plusDays(4);
    private static final LocalDate SUN = MON.plusDays(6);

    static final class MutableClock extends Clock {
        private volatile Instant now = Instant.EPOCH;
        private final ZoneId zone = BUD;

        @Override public ZoneId getZone() { return zone; }
        @Override public Clock withZone(ZoneId z) { return Clock.fixed(now, z); }
        @Override public Instant instant() { return now; }
    }

    @TestConfiguration
    static class ClockConfig {
        @Bean
        MutableClock doneMoveTestClock() {
            return new MutableClock();
        }
    }

    @Autowired private DayAdjustmentService ledger;
    @Autowired private DayAdjustmentRepository adjustments;
    @Autowired private CapacityProposalRepository proposals;
    @Autowired private PlannedBlockStarter blockStarter;
    @Autowired private WorkoutService workouts;
    @Autowired private GymScheduleService gymSchedule;
    @Autowired private TrainService trainService;
    @Autowired private WorkoutSessionRepository workoutSessions;
    @Autowired private ApplicationEventPublisher events;
    @Autowired private MesocycleDiscardService discardService;
    @Autowired private WorkoutWindowQueryService windows;
    @Autowired private EffectivePlanService effectivePlan;
    @Autowired private TrainDayAdjustmentPort trainLedger;
    @Autowired private PlannedSkipService plannedSkips;
    @Autowired private AdherenceService adherence;
    @Autowired private RecoveryPeriodPopulator recoveries;
    @Autowired private MesocycleRepository mesocycles;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private TrainPopulator train;
    @Autowired private MutableClock clock;

    private UUID owner;
    private MesocycleEntity oldBlock;

    @BeforeEach
    void setUp() {
        owner = databasePopulator.populateUser("done-move-" + UUID.randomUUID() + "@test.local");
        oldBlock = block("active", MON.minusWeeks(4));
        at(MON);
    }

    @AfterEach
    void resetClock() {
        clock.now = Instant.EPOCH;
    }

    private void at(LocalDate date) {
        clock.now = date.atTime(20, 0).atZone(BUD).toInstant();
    }

    private MesocycleEntity block(String status, LocalDate start) {
        MesocycleEntity m = train.createMesocycle(owner, "Blokk " + start, status);
        m.setStartDate(start);
        m.setEndDate(start.plusWeeks(6).minusDays(1));
        return mesocycles.saveAndFlush(m);
    }

    private WorkoutSessionEntity session(MesocycleEntity block, LocalDate day) {
        WorkoutSessionEntity s = train.createTemplateDay(owner, block.getId(),
            WorkoutService.HU_DAY_LABELS.get(day.getDayOfWeek().getValue() - 1));
        train.createExercise(owner, s.getId(), "Evezés", 0); // an empty template day is a rest day
        return s;
    }

    private void acceptMove(WorkoutSessionEntity session, LocalDate from, LocalDate to) {
        MoveSessionDay move = new MoveSessionDay(session.getId(), from, to);
        CapacityProposalEntity p = new CapacityProposalEntity();
        p.setCreatedBy(owner);
        p.setWeekStart(MON);
        p.setKind(move.kind().name());
        p.setBundle(AdjustmentDraft.toBundle(List.of(AdjustmentDraft.of(move))));
        p.setTitle("például: áttesszük");
        p.setGeneratorVersion((short) 1);
        p.setStatus("open");
        ledger.applyBundle(owner, proposals.saveAndFlush(p).getId(), UUID.randomUUID());
    }

    private void train(WorkoutSessionEntity session, LocalDate date) {
        workouts.completeAsPlanned(owner, WorkoutAsPlannedRequest.builder().templateSessionId(session.getId())
            .date(date).startedAt(date.atTime(LocalTime.of(18, 0)).atZone(BUD).toOffsetDateTime()
                .withOffsetSameInstant(ZoneOffset.UTC))
            .clientRef(UUID.randomUUID()).overrides(List.of()).build());
    }

    private void startDue(LocalDate today, MesocycleEntity expected) {
        at(today);
        blockStarter.startDue(owner);
        assertThat(mesocycles.findById(expected.getId()).orElseThrow().getStatus()).isEqualTo("active");
        assertThat(mesocycles.findById(oldBlock.getId()).orElseThrow().getStatus()).isEqualTo("archived");
    }

    private void assertMoveIsDone() {
        assertThat(adjustments.findAll().stream().filter(r -> owner.equals(r.getCreatedBy())))
            .singleElement().satisfies(r -> assertThat(r.getState()).isEqualTo(AdjustmentState.DONE.wire()));
    }

    /** Friday's session was trained on Wednesday; the block starting Thursday has its own Friday session. */
    @Test
    void theDayTheOldSessionLeftShowsTheNewBlocksSession() {
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        WorkoutSessionEntity fresh = session(next, FRI);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);

        startDue(THU, next);

        assertMoveIsDone();
        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).map(WorkoutSessionEntity::getId)
            .contains(fresh.getId());
    }

    /**
     * Monday's session was moved to Thursday; the block starting Wednesday has its own Thursday session. Monday is
     * behind him, so the move settles done (never expired) although its new day never came.
     */
    @Test
    void theDayTheOldSessionWasMovedToShowsTheNewBlocksSession() {
        WorkoutSessionEntity old = session(oldBlock, MON);
        MesocycleEntity next = block("planned", WED);
        WorkoutSessionEntity fresh = session(next, THU);
        acceptMove(old, MON, THU);

        startDue(WED, next);

        assertMoveIsDone();
        assertThat(workouts.findPlannedTemplateForDate(owner, THU)).map(WorkoutSessionEntity::getId)
            .contains(fresh.getId());
    }

    /**
     * The weekday-independent twin of {@code LedgerReadersIT.newActiveBlockExpiresTheOldBlocksSessionChanges}: every
     * move is accepted on Monday, the new block starts on the session's old day. Sunday's session can only have moved
     * to an earlier day, so that move is done; every other one expires. Either way the plan wins.
     */
    @ParameterizedTest
    @EnumSource(DayOfWeek.class)
    void onEveryWeekdayTheStartDayShowsTheNewBlocksSession(DayOfWeek weekday) {
        LocalDate startDay = MON.with(TemporalAdjusters.nextOrSame(weekday));
        boolean sunday = weekday == DayOfWeek.SUNDAY;
        WorkoutSessionEntity old = session(oldBlock, startDay);
        MesocycleEntity next = block("planned", startDay);
        WorkoutSessionEntity fresh = session(next, startDay);
        acceptMove(old, startDay, sunday ? MON : SUN);

        startDue(startDay, next);

        assertThat(adjustments.findAll().stream().filter(r -> owner.equals(r.getCreatedBy()))).singleElement()
            .satisfies(r -> assertThat(r.getState()).isEqualTo(
                (sunday ? AdjustmentState.DONE : AdjustmentState.EXPIRED).wire()));
        assertThat(workouts.findPlannedTemplateForDate(owner, startDay)).map(WorkoutSessionEntity::getId)
            .contains(fresh.getId());
    }

    // ── the other readers of the same rows ────────────────────────────────────

    /** Friday's session trained on Wednesday, then a block from Thursday with its own Friday session (slot 17:30). */
    private WorkoutSessionEntity fridayTrainedOnWednesdayThenNewBlock() {
        train.createGymSlot(owner, 4, "17:30");
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        WorkoutSessionEntity fresh = session(next, FRI);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        startDue(THU, next);
        assertMoveIsDone();
        return fresh;
    }

    /** Monday's session (slot 17:30) moved to Thursday, then a block from Wednesday that trains on Thursday at 18:00. */
    private WorkoutSessionEntity mondayMovedToThursdayThenNewBlock() {
        train.createGymSlot(owner, 0, "17:30");
        WorkoutSessionEntity old = session(oldBlock, MON);
        MesocycleEntity next = block("planned", WED);
        session(next, MON);
        WorkoutSessionEntity fresh = session(next, THU);
        acceptMove(old, MON, THU);
        train.createGymSlot(owner, 3, "18:00");
        startDue(WED, next);
        assertMoveIsDone();
        return fresh;
    }

    private List<LocalTime> gymStarts(LocalDate date) {
        return windows.windowsFor(owner, date).stream().filter(w -> "gym".equals(w.kind())).map(Window::start).toList();
    }

    private Set<LocalDate> plannedGymDates(Integer... weekdays) {
        return EffectivePlanService.plannedGymDates(Set.of(weekdays), BlockDays.NONE, trainLedger.effectiveSessions(owner, MON, SUN),
            MON, SUN);
    }

    private List<LocalDate> adherenceGymDays() {
        return adherence.range(owner, MON, SUN).days().stream()
            .filter(d -> d.sessions().stream().map(DaySession::kind).anyMatch("gym"::equals))
            .map(AdherenceService.AdherenceDay::date).toList();
    }

    @Test
    void theNewBlocksSessionKeepsItsGymWindowOnTheOldDay() {
        fridayTrainedOnWednesdayThenNewBlock();
        assertThat(gymStarts(FRI)).containsExactly(LocalTime.of(17, 30));
    }

    @Test
    void theNewBlocksSessionKeepsItsOwnTimeOnTheMovedToDay() {
        WorkoutSessionEntity fresh = mondayMovedToThursdayThenNewBlock();
        assertThat(gymStarts(THU)).containsExactly(LocalTime.of(18, 0));
        assertThat(effectivePlan.plannedSession(owner, THU)).hasValueSatisfying(p -> {
            assertThat(p.template().getId()).isEqualTo(fresh.getId());
            assertThat(p.plannedTime()).isEqualTo(LocalTime.of(18, 0));
        });
    }

    /** The missed-workout, momentum, hydration and character reads share this date set. */
    @Test
    void thePlannedGymDatesHoldBothTheTrainedMoveAndTheNewBlocksSession() {
        fridayTrainedOnWednesdayThenNewBlock();
        assertThat(plannedGymDates(4)).containsExactlyInAnyOrder(WED, FRI);
    }

    @Test
    void theNewBlocksSessionIsExcusedByAKimeloPeriod() {
        fridayTrainedOnWednesdayThenNewBlock();
        recoveries.ended(owner, PlannedSkipEntity.Reason.ILLNESS, THU, SUN);
        assertThat(plannedSkips.verdictsBetween(owner, MON, SUN).stream()
            .filter(v -> v.row().kind() == PlannedSkipEntity.Kind.GYM).map(v -> v.row().date()))
            .containsExactly(FRI);
    }

    @Test
    void theSeasonAdherenceCountsTheTrainedMoveAndTheNewBlocksSession() {
        fridayTrainedOnWednesdayThenNewBlock();
        assertThat(adherenceGymDays()).containsExactly(WED, FRI);
    }

    // ── what stays as it was ──────────────────────────────────────────────────

    @Test
    void withinTheSameBlockTheOldDayStaysEmpty() {
        train.createGymSlot(owner, 4, "17:30");
        WorkoutSessionEntity session = session(oldBlock, FRI);
        acceptMove(session, FRI, WED);
        at(WED);
        train(session, WED);
        at(THU);
        ledger.expireStale(owner, THU);

        assertMoveIsDone();
        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).isEmpty();
        assertThat(workouts.findPlannedTemplateForDate(owner, WED)).map(WorkoutSessionEntity::getId)
            .contains(session.getId());
        assertThat(gymStarts(FRI)).isEmpty();
        assertThat(plannedGymDates(4)).containsExactly(WED);
        assertThat(adherenceGymDays()).containsExactly(WED);
    }

    /** The old day was already behind him when the block started: it must never come back as a missed workout. */
    @Test
    void aDayBeforeTheNewBlockStaysHistory() {
        mondayMovedToThursdayThenNewBlock();

        assertThat(workouts.findPlannedTemplateForDate(owner, MON)).isEmpty();
        assertThat(gymStarts(MON)).isEmpty();
        assertThat(plannedGymDates(0, 3)).containsExactly(THU);
        assertThat(adherenceGymDays()).containsExactly(THU);
    }

    /** A block may start later than its stored start date; the days before the move settled stay history. */
    @Test
    void aBlockStartedLateNeverTakesADayBeforeTheMoveSettled() {
        train.createGymSlot(owner, 1, "17:30");
        WorkoutSessionEntity old = session(oldBlock, TUE);
        acceptMove(old, TUE, WED);
        at(WED);
        train(old, WED);
        MesocycleEntity late = block("planned", MON);
        session(late, TUE);

        startDue(THU, late);

        assertMoveIsDone();
        assertThat(workouts.findPlannedTemplateForDate(owner, TUE)).isEmpty();
        assertThat(plannedGymDates(1)).containsExactly(WED);
        assertThat(adherenceGymDays()).containsExactly(WED);
    }

    /** The new block rests on the old day: there is nothing to hide, so the day stays empty. */
    @Test
    void theNewBlocksRestDayStaysEmpty() {
        train.createGymSlot(owner, 4, "17:30");
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        train.createTemplateDay(owner, next.getId(), "Pén"); // a template day without exercises is a rest day
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);

        startDue(THU, next);

        assertMoveIsDone();
        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).isEmpty();
        assertThat(gymStarts(FRI)).isEmpty();
    }

    // ── found by the review of the fix ────────────────────────────────────────

    /** A block started by hand before its stored start date runs at once: its own session is never hidden. */
    @Test
    void aBlockStartedEarlyShowsItsSessionOnTheOldDay() {
        WorkoutSessionEntity old = session(oldBlock, FRI);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        MesocycleEntity next = block("planned", MON.plusWeeks(1));
        WorkoutSessionEntity fresh = session(next, FRI);

        at(THU);
        trainService.activateMesocycle(owner, next.getId());

        assertMoveIsDone();
        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).map(WorkoutSessionEntity::getId)
            .contains(fresh.getId());
    }

    /** The old block's thrown-away template still belongs to the old block. */
    @Test
    void aDiscardedOldBlocksMoveNeverHidesTheNewBlocksSession() {
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        WorkoutSessionEntity fresh = session(next, FRI);
        acceptMove(old, FRI, WED);
        at(THU);
        ledger.expireStale(owner, THU); // Wednesday passed untrained
        assertMoveIsDone();

        discardService.discard(owner, oldBlock.getId());
        blockStarter.startDue(owner);

        assertThat(mesocycles.findById(next.getId()).orElseThrow().getStatus()).isEqualTo("active");
        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).map(WorkoutSessionEntity::getId)
            .contains(fresh.getId());
    }

    /** Planned for Thursday, really started on Sunday: Friday was still the old block's and never becomes a miss. */
    @Test
    void aBlockStartedLateNeverTurnsAPassedOldDayIntoAPlannedOne() {
        train.createGymSlot(owner, 4, "17:30");
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        session(next, FRI);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        ledger.expireStale(owner, WED);
        assertMoveIsDone();

        startDue(SUN, next);

        assertThat(plannedGymDates(4)).containsExactly(WED);
        assertThat(adherenceGymDays()).containsExactly(WED);
    }

    // ── the day's owner is saved when the block really starts ─────────────────

    /** Already trained on the day the new block starts: its own session shows, the trained one keeps its window. */
    @Test
    void trainedOnTheStartDayKeepsTheWindowAndShowsTheNewBlocksSession() {
        train.createGymSlot(owner, 4, "17:30");
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", MON.plusWeeks(1));
        WorkoutSessionEntity fresh = session(next, WED);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);

        trainService.activateMesocycle(owner, next.getId()); // by hand, the same evening

        assertMoveIsDone();
        assertThat(workouts.findPlannedTemplateForDate(owner, WED)).map(WorkoutSessionEntity::getId)
            .contains(fresh.getId());
        assertThat(effectivePlan.plannedSession(owner, WED)).hasValueSatisfying(p ->
            assertThat(p.plannedTime()).isNull()); // Wednesday's own slot (none), not Friday's 17:30
        assertThat(windows.windowsFor(owner, WED)).filteredOn(w -> "gym".equals(w.kind()))
            .singleElement().satisfies(w -> assertThat(w.done()).isTrue());
        assertThat(plannedGymDates(4)).containsExactly(WED);
    }

    /** A third block never rewrites a day that has passed, even when it rests on that weekday. */
    @Test
    void aLaterBlockNeverChangesAPassedDay() {
        fridayTrainedOnWednesdayThenNewBlock();
        MesocycleEntity third = block("planned", SUN);
        session(third, SUN);

        at(SUN);
        blockStarter.startDue(owner);

        assertThat(mesocycles.findById(third.getId()).orElseThrow().getStatus()).isEqualTo("active");
        assertThat(plannedGymDates(4)).containsExactlyInAnyOrder(WED, FRI);
        assertThat(adherenceGymDays()).containsExactly(WED, FRI);
    }

    /** The move's own block runs again before the old day: that day is empty again. */
    @Test
    void reactivatingTheMovesOwnBlockEmptiesTheOldDayAgain() {
        fridayTrainedOnWednesdayThenNewBlock();

        trainService.activateMesocycle(owner, oldBlock.getId());

        assertMoveIsDone();
        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).isEmpty();
        assertThat(gymStarts(FRI)).isEmpty();
    }

    /** The new block gets its session on the old day only after it started. */
    @Test
    void aSessionAddedToTheNewBlockLaterIsNotHidden() {
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        startDue(THU, next);

        WorkoutSessionEntity fresh = session(next, FRI);

        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).map(WorkoutSessionEntity::getId)
            .contains(fresh.getId());
    }

    /** A gym week rewritten inside one block may replace the template row of the session he already did. */
    @Test
    void aTemplateReplacedInTheSameBlockNeverBringsTheSessionBack() {
        WorkoutSessionEntity old = session(oldBlock, FRI);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        ledger.expireStale(owner, WED);
        workoutSessions.delete(old); // soft delete
        session(oldBlock, FRI);

        events.publishEvent(new GymWeekChanged(owner));

        assertMoveIsDone();
        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).isEmpty();

        // ... not even when that same block is archived and started again.
        MesocycleEntity other = block("planned", THU);
        startDue(THU, other);
        trainService.activateMesocycle(owner, oldBlock.getId());
        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).isEmpty();
    }

    /** ... and a replaced template still belongs to the old block when a new one starts. */
    @Test
    void aReplacedTemplatesMoveNeverHidesTheNewBlocksSession() {
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        WorkoutSessionEntity fresh = session(next, FRI);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        ledger.expireStale(owner, WED);
        workoutSessions.delete(old);

        startDue(THU, next);

        assertThat(workouts.findPlannedTemplateForDate(owner, FRI)).map(WorkoutSessionEntity::getId)
            .contains(fresh.getId());
    }

    /** The mark is the server's own: the app still gets exactly the contract's three fields. */
    @Test
    void theSavedMarkNeverReachesTheApi() {
        fridayTrainedOnWednesdayThenNewBlock();

        assertThat(adjustments.findAll().stream().filter(r -> owner.equals(r.getCreatedBy())))
            .singleElement().satisfies(r -> assertThat(r.getPayload()).hasSizeGreaterThan(3));
        assertThat(ledger.list(owner, MON, SUN)).singleElement().satisfies(v ->
            assertThat(CapacityAdjustmentMapper.toDto(v).getPayload())
                .isEqualTo(Map.of("templateSessionId", ((MoveSessionDay) v.payload()).templateSessionId().toString(),
                    "fromDate", FRI.toString(), "toDate", WED.toString())));
    }

    // ── a passed day is frozen, whatever happens to the new block's plan ──────

    /** The new block rested on Friday; giving it a Friday session on Sunday must not make last Friday a miss. */
    @Test
    void aSessionAddedAfterTheDayPassedNeverMakesItPlanned() {
        train.createGymSlot(owner, 4, "17:30");
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        startDue(THU, next);

        at(SUN);
        session(next, FRI);
        ledger.expireStale(owner, SUN);

        assertThat(plannedGymDates(4)).containsExactly(WED);
        assertThat(adherenceGymDays()).containsExactly(WED);
    }

    /** The new block trained on Friday; emptying its Friday on Sunday must not take last Friday out of the plan. */
    @Test
    void aSessionRemovedAfterTheDayPassedStaysInThePlan() {
        WorkoutSessionEntity fresh = fridayTrainedOnWednesdayThenNewBlock();

        at(SUN);
        workoutSessions.delete(fresh);
        ledger.expireStale(owner, SUN);

        assertThat(plannedGymDates(4)).containsExactlyInAnyOrder(WED, FRI);
        assertThat(adherenceGymDays()).containsExactly(WED, FRI);
    }

    /** A session added before the day passes is saved by the next sweep, so it stays planned afterwards. */
    @Test
    void aSessionAddedInTimeIsKeptByTheSweep() {
        train.createGymSlot(owner, 4, "17:30");
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        startDue(THU, next);
        session(next, FRI);

        assertThat(ledger.expireStale(owner, THU)).isEmpty(); // no state change to report
        at(SUN);

        assertThat(plannedGymDates(4)).containsExactlyInAnyOrder(WED, FRI);
        assertThat(adherenceGymDays()).containsExactly(WED, FRI);
    }

    /** Trained on the start day, and the new week has a slot that day (the old weekday's slot kept or dropped). */
    @ParameterizedTest
    @ValueSource(booleans = {true, false})
    void theStartDayUsesItsOwnGymSlot(boolean oldSlotKept) {
        train.createGymSlot(owner, 4, "17:30");
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", MON.plusWeeks(1));
        session(next, WED);
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        ledger.expireStale(owner, WED);
        List<GymScheduleSlotInput> slots = new ArrayList<>();
        slots.add(GymScheduleSlotInput.builder().dayOfWeek(2).time("18:00").build());
        if (oldSlotKept) {
            slots.add(GymScheduleSlotInput.builder().dayOfWeek(4).time("17:30").build());
        }
        gymSchedule.replaceSchedule(owner, slots);

        trainService.activateMesocycle(owner, next.getId());

        assertThat(windows.windowsFor(owner, WED)).filteredOn(w -> "gym".equals(w.kind()))
            .singleElement().satisfies(w -> {
                assertThat(w.start()).isEqualTo(LocalTime.of(18, 0));
                assertThat(w.done()).isTrue();
            });
        assertThat(plannedGymDates(oldSlotKept ? new Integer[] {2, 4} : new Integer[] {2})).contains(WED);
    }

    // ── every write that changes a block's days saves them at once (no sweep needed) ──

    @Test
    void aSessionFilledInBeforeTheDayStaysPlannedWithoutASweep() {
        train.createGymSlot(owner, 4, "17:30");
        WorkoutSessionEntity old = session(oldBlock, FRI);
        MesocycleEntity next = block("planned", THU);
        WorkoutSessionEntity rest = train.createTemplateDay(owner, next.getId(), "Pén");
        acceptMove(old, FRI, WED);
        at(WED);
        train(old, WED);
        startDue(THU, next);

        trainService.replaceDayExercises(owner, next.getId(), rest.getId(),
            List.of(GymExerciseInput.builder().name("Evezés").muscle("back").warmupSets(1)
                .workingSets(3).repMin(8).repMax(10).targetRIR(1).type(GymExerciseInput.TypeEnum.COMPOUND).build()));
        at(SUN);

        assertThat(plannedGymDates(4)).containsExactlyInAnyOrder(WED, FRI);
        assertThat(adherenceGymDays()).containsExactly(WED, FRI);
    }

    @Test
    void aSessionEmptiedBeforeTheDayNeverBecomesAMissWithoutASweep() {
        WorkoutSessionEntity fresh = fridayTrainedOnWednesdayThenNewBlock();

        trainService.replaceDayExercises(owner, fresh.getMesocycleId(), fresh.getId(), List.of());
        at(SUN);

        assertThat(plannedGymDates(4)).containsExactly(WED);
        assertThat(adherenceGymDays()).containsExactly(WED);
    }

    @Test
    void aDiscardedNewBlockNeverLeavesAMissWithoutASweep() {
        WorkoutSessionEntity fresh = fridayTrainedOnWednesdayThenNewBlock();

        discardService.discard(owner, fresh.getMesocycleId());
        at(SUN);

        assertThat(plannedGymDates(4)).containsExactly(WED);
        assertThat(adherenceGymDays()).containsExactly(WED);
    }
}
