package io.mrkuhne.mezo.feature.credit;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.feature.credit.service.MonthlyGrantJob;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** mezo-r36n9.458 spec §4.2: the monthly grant comes on the cycle day, capped by the ceiling, once. */
class MonthlyGrantJobIT extends AbstractIntegrationTest {

    @Autowired private MonthlyGrantJob job;
    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditAccountRepository accounts;
    @Autowired private DatabasePopulator databasePopulator;

    private UUID pro(String email, int balance) {
        UUID u = databasePopulator.populateUser(email);
        var a = ledger.account(u);
        a.setTier(Tier.PRO);
        a.setTierComped(true);
        a.setCycleAnchor(LocalDate.of(2026, 11, 14));
        accounts.save(a);
        if (balance > 0) {
            ledger.post(u, CreditKind.ADJUST, balance, null, "test:seed");
        }
        return u;
    }

    @Test
    void grantRespectsCeiling() {
        UUID near = pro("grant-near@test.local", 950);
        UUID full = pro("grant-full@test.local", 1000);
        UUID empty = pro("grant-empty@test.local", 0);
        job.grant(LocalDate.of(2026, 12, 14));
        assertThat(ledger.balance(near)).isEqualTo(1000);
        assertThat(ledger.balance(full)).isEqualTo(1000);
        assertThat(ledger.balance(empty)).isEqualTo(500);
    }

    @Test
    void grantIsOncePerCycleDayAndOnlyOnIt() {
        UUID u = pro("grant-once@test.local", 0);
        job.grant(LocalDate.of(2026, 12, 13));
        assertThat(ledger.balance(u)).isZero();
        job.grant(LocalDate.of(2026, 12, 14));
        job.grant(LocalDate.of(2026, 12, 14));
        assertThat(ledger.balance(u)).isEqualTo(500);
    }
}
