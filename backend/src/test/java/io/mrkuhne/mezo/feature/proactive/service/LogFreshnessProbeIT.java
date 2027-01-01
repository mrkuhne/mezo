package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;

/** "Something was logged since": of any kind and any age, an edit and a deletion too (mezo-r36n9.585, mezo-hszs). */
@Import(FactSamples.class)
class LogFreshnessProbeIT extends AbstractIntegrationTest {

    @Autowired private LogFreshnessProbe probe;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private UserPopulator userPopulator;
    @Autowired private FactSamples samples;
    @Autowired private JdbcTemplate jdbc;

    @Test
    void reportsTrueWhenALogLandsInsideTheWindowAfterTheTimestamp() {
        UUID user = userPopulator.createUser("probe-fresh@test.local").getId();
        LocalDate from = LocalDate.now().minusDays(13);
        LocalDate to = LocalDate.now();
        Instant before = Instant.now().minusSeconds(60);

        sleepLogPopulator.createSleepLog(user, from.plusDays(3), new BigDecimal("7.0"), 8);

        assertThat(probe.anyLoggedAfter(user, from, to, before)).isTrue();
    }

    @Test
    void reportsFalseWhenTheLogIsOlderThanTheTimestamp() {
        UUID user = userPopulator.createUser("probe-stale@test.local").getId();
        LocalDate from = LocalDate.now().minusDays(13);
        LocalDate to = LocalDate.now();

        sleepLogPopulator.createSleepLog(user, from.plusDays(3), new BigDecimal("7.0"), 8);

        assertThat(probe.anyLoggedAfter(user, from, to, Instant.now().plusSeconds(60))).isFalse();
    }

    @Test
    void reportsFalseWhenTheLogFallsOutsideTheWindow() {
        UUID user = userPopulator.createUser("probe-outside@test.local").getId();
        LocalDate from = LocalDate.now().minusDays(13);
        LocalDate to = LocalDate.now();

        sleepLogPopulator.createSleepLog(user, from.minusDays(5), new BigDecimal("7.0"), 8);

        assertThat(probe.anyLoggedAfter(user, from, to, Instant.now().minusSeconds(60))).isFalse();
    }

    @Test
    void isOwnershipScoped() {
        UUID mine = userPopulator.createUser("probe-mine@test.local").getId();
        UUID theirs = userPopulator.createUser("probe-theirs@test.local").getId();
        LocalDate from = LocalDate.now().minusDays(13);
        LocalDate to = LocalDate.now();

        sleepLogPopulator.createSleepLog(theirs, from.plusDays(1), new BigDecimal("7.0"), 8);

        assertThat(probe.anyLoggedAfter(mine, from, to, Instant.now().minusSeconds(60))).isFalse();
    }

    /** Weeks the system no longer writes again still say that they are old, with his own button beside it. */
    @Test
    void editedOldMealMarksTheWeeklyReview() {
        LocalDate day = LocalDate.now().minusDays(40);
        UUID owner = logged(FactType.MEAL, day);
        assertThat(marked(owner, day)).isFalse();

        jdbc.update("update meal set updated_at = now(), title = 'Más étel' where created_by = ?", owner);

        assertThat(marked(owner, day)).isTrue();
    }

    @Test
    void deletedSportMarksTheWeeklyReview() {
        LocalDate day = LocalDate.now().minusDays(40);
        UUID owner = logged(FactType.SPORT, day);

        jdbc.update("update sport_session set is_deleted = true where created_by = ?", owner);

        assertThat(marked(owner, day)).isTrue();
    }

    /** The watch sends steps with every sync, and a timetable says nothing about a day that is over. */
    @Test
    void theWatchAndTheTimetableMarkNothing() {
        LocalDate day = LocalDate.now().minusDays(1);
        UUID owner = samples.owner();
        samples.facts(day).get(FactType.DAILY_METRIC).accept(owner);
        samples.facts(day).get(FactType.PLANNED_SESSION).accept(owner);

        assertThat(marked(owner, day)).isFalse();
    }

    /** Opening the habits page makes the day's rows, and a sweep finds the people in an old entry: he logged nothing. */
    @Test
    void whatTheAppWritesByItselfMarksNothing() {
        LocalDate day = LocalDate.now().minusDays(1);
        UUID owner = samples.owner();
        for (FactType type : List.of(FactType.HABIT, FactType.NEEDS, FactType.MENTION, FactType.WATCH_WORKOUT)) {
            samples.facts(day).get(type).accept(owner);
            jdbc.update("delete from fact_change where created_by = ? and fact_type <> ?", owner, type.name());

            assertThat(marked(owner, day)).as(type.name()).isFalse();
        }
    }

    private UUID logged(FactType type, LocalDate day) {
        UUID owner = samples.owner();
        samples.facts(day).get(type).accept(owner);
        jdbc.update("delete from fact_change where created_by = ?", owner);
        return owner;
    }

    private boolean marked(UUID owner, LocalDate day) {
        return probe.anyLoggedAfter(owner, day.minusDays(3), day.plusDays(3), Instant.now().minusSeconds(60));
    }
}
