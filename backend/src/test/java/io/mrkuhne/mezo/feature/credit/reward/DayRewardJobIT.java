package io.mrkuhne.mezo.feature.credit.reward;

import static io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part.DONE;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardJob;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardReader;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayFacts;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Session;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

/** mezo-r36n9.480: the night job pays yesterday and the day before once, and the week on Monday once. */
class DayRewardJobIT extends AbstractIntegrationTest {

    @Autowired private DayRewardJob job;
    @Autowired private CreditLedgerService ledger;
    @Autowired private DatabasePopulator databasePopulator;
    @MockitoBean private DayRewardReader reader;

    private static DayFacts full(LocalDate d) {
        return new DayFacts(d, false, DONE, DONE, 4, true, 2000, 2000, 150, 140, List.of(new Session("gym", false, true)));
    }

    private void everyDayFull(UUID u) {
        answer(u, false);
    }

    private void answer(UUID u, boolean kimelo) {
        when(reader.facts(eq(u), any(LocalDate.class), any(LocalDate.class), any(LocalDate.class))).thenAnswer(i -> {
            java.util.List<DayFacts> out = new java.util.ArrayList<>();
            for (LocalDate d = i.getArgument(1); !d.isAfter(i.getArgument(2)); d = d.plusDays(1)) {
                out.add(full(d).withExcused(kimelo));
            }
            return out;
        });
    }

    @Test
    void yesterdayAndTheDayBeforeArePaidOnce() {
        UUID u = databasePopulator.populateUser("reward-once@test.local");
        everyDayFull(u);
        job.reward(u, LocalDate.of(2026, 12, 23)); // a Wednesday
        assertThat(ledger.balance(u)).isEqualTo(20);
        job.reward(u, LocalDate.of(2026, 12, 23));
        job.reward(u, LocalDate.of(2026, 12, 24));
        assertThat(ledger.balance(u)).isEqualTo(30);
        assertThat(ledger.posted(u, "earn:perfect-day:2026-12-22")).isTrue();
        assertThat(ledger.posted(u, "earn:checkins:2026-12-23")).isTrue();
    }

    @Test
    void mondayPaysTheWeekOnce() {
        UUID u = databasePopulator.populateUser("reward-week@test.local");
        everyDayFull(u);
        job.reward(u, LocalDate.of(2026, 12, 21));
        job.reward(u, LocalDate.of(2026, 12, 21));
        assertThat(ledger.posted(u, "earn:perfect-week:2026-12-14")).isTrue();
        assertThat(ledger.balance(u)).isEqualTo(30);
    }

    @Test
    void daysBeforeTheStartArePaidNothing() {
        UUID u = databasePopulator.populateUser("reward-start@test.local");
        everyDayFull(u);
        job.reward(u, LocalDate.of(2026, 12, 16)); // judges 12-14 (before the start) and 12-15
        assertThat(ledger.balance(u)).isEqualTo(10);
        assertThat(ledger.posted(u, "earn:checkins:2026-12-14")).isFalse();
    }

    /** Review I1: Sunday's late entries land after Monday's run — Tuesday judges the week again. */
    @Test
    void tuesdayJudgesTheWeekAgain() {
        UUID u = databasePopulator.populateUser("reward-tuesday@test.local");
        when(reader.facts(eq(u), any(LocalDate.class), any(LocalDate.class), any(LocalDate.class))).thenAnswer(i -> {
            LocalDate from = i.getArgument(1);
            LocalDate to = i.getArgument(2);
            LocalDate today = i.getArgument(3);
            java.util.List<DayFacts> out = new java.util.ArrayList<>();
            for (LocalDate d = from; !d.isAfter(to); d = d.plusDays(1)) {
                boolean lateSunday = d.getDayOfWeek() == java.time.DayOfWeek.SATURDAY
                        || d.getDayOfWeek() == java.time.DayOfWeek.FRIDAY;
                out.add(lateSunday && today.getDayOfWeek() == java.time.DayOfWeek.MONDAY
                        ? full(d).withCheckins(3) : full(d));
            }
            return out;
        });
        job.reward(u, LocalDate.of(2026, 12, 28)); // Monday: two short days, no bonus yet
        assertThat(ledger.posted(u, "earn:perfect-week:2026-12-21")).isFalse();
        job.reward(u, LocalDate.of(2026, 12, 29)); // Tuesday: the late entries landed
        assertThat(ledger.posted(u, "earn:perfect-week:2026-12-21")).isTrue();
    }

    @Test
    void aKimeloDayPaysNothing() {
        UUID u = databasePopulator.populateUser("reward-kimelo@test.local");
        answer(u, true);
        job.reward(u, LocalDate.of(2026, 12, 23));
        assertThat(ledger.balance(u)).isZero();
    }
}
