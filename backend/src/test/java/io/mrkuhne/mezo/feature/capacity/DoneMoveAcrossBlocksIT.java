package io.mrkuhne.mezo.feature.capacity;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.WorkoutAsPlannedRequest;
import io.mrkuhne.mezo.feature.capacity.entity.AdjustmentState;
import io.mrkuhne.mezo.feature.capacity.entity.CapacityProposalEntity;
import io.mrkuhne.mezo.feature.capacity.repository.CapacityProposalRepository;
import io.mrkuhne.mezo.feature.capacity.repository.DayAdjustmentRepository;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentDraft;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.MoveSessionDay;
import io.mrkuhne.mezo.feature.capacity.service.DayAdjustmentService;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.service.PlannedBlockStarter;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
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
    private static final LocalDate WED = MON.plusDays(2);
    private static final LocalDate THU = MON.plusDays(3);
    private static final LocalDate FRI = MON.plusDays(4);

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
}
