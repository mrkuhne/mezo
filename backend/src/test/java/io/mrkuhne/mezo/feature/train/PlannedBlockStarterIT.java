package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.service.MesoTemplateService;
import io.mrkuhne.mezo.feature.train.service.MesocyclePauseService;
import io.mrkuhne.mezo.feature.train.service.PlannedBlockStarter;
import io.mrkuhne.mezo.feature.train.service.TrainService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.fixture.AbBlock;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.MesoTemplatePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Queue;
import java.util.UUID;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Import;
import org.springframework.context.event.EventListener;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * A planned block starts on its day (mezo-r36n9.113 Task 6, fix round 1): concurrent reads activate it once, only the
 * newest due planned run that starts after the running one is ever activated, and older overdue ones are left alone.
 * Clock pinned to Saturday 2026-11-21. All values invented.
 */
@Import({YearPlanContractIT.PinnedClockConfig.class, PlannedBlockStarterIT.Events.class})
class PlannedBlockStarterIT extends AbstractIntegrationTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 11, 21);

    @TestConfiguration
    static class Events {
        final Queue<MesocycleActivated> seen = new ConcurrentLinkedQueue<>();

        @EventListener
        void on(MesocycleActivated e) {
            seen.add(e);
        }
    }

    @Autowired private PlannedBlockStarter starter;
    @Autowired private TrainService trainService;
    @Autowired private MesocyclePauseService pauseService;
    @Autowired private MesoTemplateService templateService;
    @Autowired private MesoTemplatePopulator templatePopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private MesocycleRepository mesocycleRepository;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private Events events;
    @Autowired private JdbcTemplate jdbc;

    @BeforeEach
    void clearEvents() {
        events.seen.clear();
    }

    private UUID stamp(UUID owner, LocalDate start, MesoTemplateStartRequest.StatusEnum status) {
        UUID template = templatePopulator.template(owner).getId();
        return templateService.start(owner, template,
            MesoTemplateStartRequest.builder().startDate(start).status(status).build()).getId();
    }

    private MesocycleEntity meso(UUID owner, LocalDate start, String status) {
        MesocycleEntity m = trainPopulator.createMesocycle(owner, "Blokk " + start, status);
        m.setStartDate(start);
        m.setEndDate(start.plusWeeks(6));
        return mesocycleRepository.saveAndFlush(m);
    }

    private String status(UUID id) {
        return mesocycleRepository.findById(id).orElseThrow().getStatus();
    }

    private long activations(UUID mesoId) {
        return events.seen.stream().filter(e -> e.mesocycleId().equals(mesoId)).count();
    }

    @Test
    void concurrentReadsActivateOnce() throws Exception {
        UUID owner = databasePopulator.populateUser("starter-race@test.local");
        UUID old = stamp(owner, LocalDate.of(2026, 11, 2), MesoTemplateStartRequest.StatusEnum.ACTIVE);
        UUID due = stamp(owner, TODAY, MesoTemplateStartRequest.StatusEnum.PLANNED);

        int threads = 4;
        CyclicBarrier barrier = new CyclicBarrier(threads);
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        try {
            List<Future<?>> runs = new ArrayList<>();
            for (int i = 0; i < threads; i++) {
                runs.add(pool.submit(() -> {
                    barrier.await(10, TimeUnit.SECONDS);
                    starter.startDue(owner);
                    return null;
                }));
            }
            for (Future<?> f : runs) f.get(30, TimeUnit.SECONDS); // any exception fails the test here
        } finally {
            pool.shutdownNow();
        }

        assertThat(status(due)).isEqualTo("active");
        assertThat(status(old)).isEqualTo("archived");
        assertThat(activations(due)).isEqualTo(1);
        Integer rows = jdbc.queryForObject("select count(*) from muscle_group_volume_log where mesocycle_id = ? "
            + "and is_deleted = false", Integer.class, due);
        Integer muscles = jdbc.queryForObject("select count(distinct muscle) from muscle_group_volume_log "
            + "where mesocycle_id = ? and is_deleted = false", Integer.class, due);
        assertThat(rows).isPositive().isEqualTo(muscles);
    }

    @Test
    void secondCallIsANoOp() {
        UUID owner = databasePopulator.populateUser("starter-twice@test.local");
        UUID due = stamp(owner, TODAY, MesoTemplateStartRequest.StatusEnum.PLANNED);

        starter.startDue(owner);
        starter.startDue(owner);

        assertThat(status(due)).isEqualTo("active");
        assertThat(activations(due)).isEqualTo(1);
    }

    @Test
    void plannedRunDatedBeforeTheActiveOneNeverActivates() {
        UUID owner = databasePopulator.populateUser("starter-stale@test.local");
        MesocycleEntity running = meso(owner, LocalDate.of(2026, 11, 16), "active");
        MesocycleEntity stale = meso(owner, LocalDate.of(2026, 11, 10), "planned");

        starter.startDue(owner);

        assertThat(status(stale.getId())).isEqualTo("planned");
        assertThat(status(running.getId())).isEqualTo("active");
        assertThat(events.seen).isEmpty();
    }

    @Test
    void onlyTheNewestOverdueRunActivatesAndRepeatedReadsNeverFlip() {
        UUID owner = databasePopulator.populateUser("starter-newest@test.local");
        MesocycleEntity older = meso(owner, LocalDate.of(2026, 11, 18), "planned");
        MesocycleEntity newest = meso(owner, LocalDate.of(2026, 11, 20), "planned");

        starter.startDue(owner);
        starter.startDue(owner);
        starter.startDue(owner);

        assertThat(status(newest.getId())).isEqualTo("active");
        assertThat(status(older.getId())).isEqualTo("planned");
        assertThat(activations(newest.getId())).isEqualTo(1);
        assertThat(events.seen).hasSize(1);
    }

    @Test
    void doesNotStartWhilePaused() {
        UUID owner = databasePopulator.populateUser("starter-paused@test.local");
        MesocycleEntity paused = meso(owner, LocalDate.of(2026, 11, 2), "paused");
        MesocycleEntity due = meso(owner, LocalDate.of(2026, 11, 20), "planned");

        starter.startDue(owner);

        assertThat(status(due.getId())).isEqualTo("planned");
        assertThat(status(paused.getId())).isEqualTo("paused");
        assertThat(events.seen).isEmpty();
    }

    /** The A and the B week are calendar weeks (mezo-r36n9.593): on a Saturday the block still waits for its Monday. */
    @Test
    void twoAlternatingWeeksDoNotStartEarlyOnASaturday() {
        UUID owner = databasePopulator.populateUser("starter-ab@test.local");
        UUID template = templateService.create(owner, AbBlock.template(7)).getId();
        UUID planned = templateService.start(owner, template, MesoTemplateStartRequest.builder()
            .startDate(LocalDate.of(2026, 11, 30)).status(MesoTemplateStartRequest.StatusEnum.PLANNED).build()).getId();
        MesocycleEntity running = meso(owner, LocalDate.of(2026, 11, 2), "active");

        assertThatThrownBy(() -> trainService.activateMesocycle(owner, planned))
            .isInstanceOf(SystemRuntimeErrorException.class).hasMessageContaining("TRAIN_WEEK_VARIANT_MONDAY");

        assertThat(status(planned)).isEqualTo("planned");
        assertThat(status(running.getId())).isEqualTo("active");
    }

    /** An A–B block restarted on a Saturday waits for its Monday; until then the old one goes on (mezo-r36n9.623). */
    @Test
    void aRestartedAbBlockWaitsForMondayAndTheOldOneRunsUntilThen() {
        UUID owner = databasePopulator.populateUser("starter-ab-restart@test.local");
        UUID old = abRun(owner);

        var again = templateService.restart(owner, old, false);

        assertThat(again.getStartDate()).isEqualTo(LocalDate.of(2026, 11, 23));
        assertThat(again.getStatus().getValue()).isEqualTo("planned");
        assertThat(status(old)).as("no days without a block").isEqualTo("active");
    }

    /** A paused block would hold the planned one back for ever (the starter waits for his hand), so it closes at once. */
    @Test
    void aPausedAbBlockClosesWhenItIsRestarted() {
        UUID owner = databasePopulator.populateUser("starter-ab-paused@test.local");
        UUID old = abRun(owner);
        pauseService.pause(owner, old);

        var again = templateService.restart(owner, old, false);

        assertThat(again.getStatus().getValue()).isEqualTo("planned");
        assertThat(status(old)).isEqualTo("archived");
    }

    /** Asked twice before the Monday, there is still one block waiting for it. */
    @Test
    void anAbBlockRestartedTwiceWaitsOnce() {
        UUID owner = databasePopulator.populateUser("starter-ab-twice@test.local");
        UUID old = abRun(owner);

        var first = templateService.restart(owner, old, false);
        var second = templateService.restart(owner, old, false);

        assertThat(second.getId()).isEqualTo(first.getId());
        assertThat(mesocycleRepository.findByCreatedByAndStatusAndDeletedFalse(owner, "planned")).hasSize(1);
    }

    private UUID abRun(UUID owner) {
        UUID template = templateService.create(owner, AbBlock.template(7)).getId();
        return templateService.start(owner, template, MesoTemplateStartRequest.builder()
            .startDate(LocalDate.of(2026, 11, 9)).status(MesoTemplateStartRequest.StatusEnum.ACTIVE).build()).getId();
    }
}
