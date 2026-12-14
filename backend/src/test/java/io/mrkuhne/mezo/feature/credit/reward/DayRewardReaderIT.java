package io.mrkuhne.mezo.feature.credit.reward;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardReader;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayFacts;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** mezo-r36n9.480: the facts of a day read from check-ins, Szokások and the season judgement. */
class DayRewardReaderIT extends AbstractIntegrationTest {

    @Autowired private DayRewardReader reader;
    @Autowired private CheckInRepository checkIns;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private PlatformTransactionManager txManager;

    private void slot(UUID u, LocalDate d, String slot) {
        new TransactionTemplate(txManager).executeWithoutResult(s -> checkIns.insertSlotIfAbsent(u, d, slot, "done"));
    }

    @Test
    void theFourSlotsCountAndNothingPlannedIsNotPartOfTheDay() {
        UUID u = databasePopulator.populateUser("reward-facts@test.local");
        LocalDate today = LocalDate.now();
        LocalDate d = today.minusDays(1);
        for (String slot : new String[] {"06:30", "10:00", "14:00"}) {
            slot(u, d, slot);
        }
        assertThat(reader.facts(u, d, today).checkinsDone()).isEqualTo(3);
        slot(u, d, "20:00");
        DayFacts f = reader.facts(u, d, today);
        assertThat(f.checkinsDone()).isEqualTo(4);
        assertThat(f.morning()).isEqualTo(Part.NONE);
        assertThat(f.evening()).isEqualTo(Part.NONE);
        assertThat(f.sessions()).isEmpty();
        assertThat(f.foodLogged()).isFalse();
    }
}
