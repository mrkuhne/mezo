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
        when(reader.facts(eq(u), any(), any())).thenAnswer(i -> full(i.getArgument(1)));
    }

    @Test
    void yesterdayAndTheDayBeforeArePaidOnce() {
        UUID u = databasePopulator.populateUser("reward-once@test.local");
        everyDayFull(u);
        job.reward(u, LocalDate.of(2026, 12, 16)); // a Wednesday
        assertThat(ledger.balance(u)).isEqualTo(20);
        job.reward(u, LocalDate.of(2026, 12, 16));
        job.reward(u, LocalDate.of(2026, 12, 17));
        assertThat(ledger.balance(u)).isEqualTo(30);
        assertThat(ledger.posted(u, "earn:perfect-day:2026-12-15")).isTrue();
        assertThat(ledger.posted(u, "earn:checkins:2026-12-16")).isTrue();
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
    void aKimeloDayPaysNothing() {
        UUID u = databasePopulator.populateUser("reward-kimelo@test.local");
        when(reader.facts(eq(u), any(), any())).thenAnswer(i -> full(i.getArgument(1)).withExcused(true));
        job.reward(u, LocalDate.of(2026, 12, 16));
        assertThat(ledger.balance(u)).isZero();
    }
}
