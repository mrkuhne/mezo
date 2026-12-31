package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.FactChangeListener;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.feature.lifelog.repository.FactChangeRepository;
import io.mrkuhne.mezo.feature.lifelog.service.FactChangeDispatcher;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Duration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/** What the database noted reaches everyone who listens, and nothing is lost on the way (mezo-r36n9.585). */
@Transactional
class FactChangeDispatcherIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 10);

    @Autowired private JdbcTemplate jdbc;
    @Autowired private FactChangeRepository changes;
    @Autowired private UserPopulator users;
    @Autowired private PlatformTransactionManager transactions;

    private final List<FactsChangedEvent> heard = new ArrayList<>();
    private UUID owner;

    @BeforeEach
    void anOwner() {
        owner = users.createUser().getId();
    }

    @Test
    void whatChangedIsToldOncePerOwner() {
        UUID other = users.createUser().getId();
        water(owner, DAY);
        water(owner, DAY.minusDays(4));
        weight(owner, DAY.minusDays(1));
        water(other, DAY.minusDays(9));

        assertThat(dispatcher(heard::add).dispatch()).isEqualTo(4);

        assertThat(heard).containsExactlyInAnyOrder(
            new FactsChangedEvent(owner, DAY.minusDays(4), DAY, false, Set.of(FactType.WATER, FactType.WEIGHT), Set.of()),
            new FactsChangedEvent(other, DAY.minusDays(9), DAY.minusDays(9), false, Set.of(FactType.WATER), Set.of()));
    }

    @Test
    void whatWasToldIsNotToldAgain() {
        water(owner, DAY);
        dispatcher(heard::add).dispatch();
        heard.clear();

        assertThat(dispatcher(heard::add).dispatch()).isZero();
        assertThat(heard).isEmpty();

        water(owner, DAY);
        dispatcher(heard::add).dispatch();
        assertThat(heard).as("the same day changes again later").hasSize(1);
    }

    @Test
    void aStateWithoutADayAndAnOpenPeriodAreSaidAsSuch() {
        note("standing.GOAL", null, null);
        note("PLANNED_SESSION", null, null);
        note("RECOVERY", DAY, null);
        note("WATER", DAY.minusDays(2), DAY.minusDays(2));

        dispatcher(heard::add).dispatch();

        assertThat(heard).containsExactly(new FactsChangedEvent(owner, DAY.minusDays(2), null, true,
            Set.of(FactType.PLANNED_SESSION, FactType.RECOVERY, FactType.WATER), Set.of(StandingType.GOAL)));
    }

    @Test
    void aListenerThatFailsDoesNotSilenceTheOthers() {
        water(owner, DAY);

        dispatcher(event -> {
            throw new UnsupportedOperationException("broken listener");
        }, heard::add).dispatch();

        assertThat(heard).hasSize(1);
        assertThat(untold()).isZero();
    }

    @Test
    void aKindThisVersionDoesNotKnowHoldsNothingBack() {
        note("SOMETHING_NEWER", DAY, DAY);
        note("standing.SOMETHING_NEWER", null, null);
        water(owner, DAY);

        dispatcher(heard::add).dispatch();

        assertThat(heard).singleElement().satisfies(event -> assertThat(event.types()).containsExactly(FactType.WATER));
        assertThat(untold()).isZero();
    }

    @Test
    void afterAMonthTheNewestEntryOfADayAndTypeStays() {
        for (int daysAgo : List.of(70, 50, 40)) {
            old("WATER", DAY, daysAgo);
        }
        old("WATER", DAY.minusDays(1), 60);
        old("standing.GOAL", null, 60);
        old("standing.GOAL", null, 45);
        note("WATER", DAY, DAY);

        assertThat(dispatcher().compact()).isEqualTo(3);

        assertThat(jdbc.queryForList("select fact_type || coalesce(' ' || day_from, '') || case when processed_at is null"
            + " then ' new' else ' ' || (current_date - processed_at::date) end from fact_change where created_by = ?"
            + " order by id", String.class, owner)).containsExactly("WATER 2026-06-10 40", "WATER 2026-06-09 60",
                "standing.GOAL 45", "WATER 2026-06-10 new");
    }

    @Test
    void touchesSaysWhichDaysMayHaveChanged() {
        FactsChangedEvent days = event(DAY, DAY.plusDays(1), false);
        assertThat(days.touches(DAY)).isTrue();
        assertThat(days.touches(DAY.plusDays(1))).isTrue();
        assertThat(days.touches(DAY.minusDays(1))).isFalse();
        assertThat(days.touches(DAY.plusDays(2))).isFalse();
        assertThat(event(DAY, null, false).touches(DAY.plusDays(40))).isTrue();
        assertThat(event(null, null, true).touches(DAY)).isTrue();
        assertThat(event(null, null, false).touches(DAY)).isFalse();
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    void aSaveThatWasRolledBackLeavesNothing() {
        inTransaction().executeWithoutResult(status -> {
            water(owner, DAY);
            status.setRollbackOnly();
        });

        assertThat(untold()).isZero();
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    void twoSavesOfTheSameDayDoNotWaitForEachOther() {
        inTransaction().executeWithoutResult(status -> {
            water(owner, DAY);
            CompletableFuture<Void> second = CompletableFuture.runAsync(
                () -> inTransaction().executeWithoutResult(s -> water(owner, DAY)));
            assertThat(second.orTimeout(Duration.ofSeconds(10).toMillis(), TimeUnit.MILLISECONDS))
                .succeedsWithin(Duration.ofSeconds(10));
        });

        assertThat(untold()).isEqualTo(2);
        dispatcher(heard::add).dispatch();
        assertThat(heard).hasSize(1);
        assertThat(untold()).isZero();
    }

    private FactChangeDispatcher dispatcher(FactChangeListener... listeners) {
        return new FactChangeDispatcher(changes, List.of(listeners));
    }

    private TransactionTemplate inTransaction() {
        return new TransactionTemplate(transactions);
    }

    private FactsChangedEvent event(LocalDate from, LocalDate to, boolean undated) {
        return new FactsChangedEvent(owner, from, to, undated, Set.of(), Set.of());
    }

    private void water(UUID user, LocalDate day) {
        jdbc.update("insert into water_log (created_by, log_date, amount_ml) values (?, ?, 300)", user, day);
    }

    private void weight(UUID user, LocalDate day) {
        jdbc.update("insert into weight_log (created_by, date, weight_kg) values (?, ?, 80)", user, day);
    }

    private void note(String type, LocalDate from, LocalDate to) {
        jdbc.update("insert into fact_change (created_by, fact_type, day_from, day_to) values (?, ?, ?, ?)", owner, type,
            from, to);
    }

    private void old(String type, LocalDate day, int daysAgo) {
        jdbc.update("insert into fact_change (created_by, fact_type, day_from, day_to, changed_at, processed_at)"
            + " values (?, ?, ?, ?, now() - make_interval(days => ?), now() - make_interval(days => ?))", owner, type, day,
            day, daysAgo, daysAgo);
    }

    private int untold() {
        return jdbc.queryForObject("select count(*) from fact_change where created_by = ? and processed_at is null",
            Integer.class, owner);
    }
}
