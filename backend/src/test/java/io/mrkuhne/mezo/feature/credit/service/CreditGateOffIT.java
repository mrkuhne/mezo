package io.mrkuhne.mezo.feature.credit.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.credit.entity.CreditFeature;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.repository.FeatureUsageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** mezo-r36n9.458 rollout §4.7: with gating off nothing is refused or spent, but usage is counted. */
class CreditGateOffIT extends AbstractIntegrationTest {

    @Autowired private CreditGate gate;
    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditAccountRepository accountRepository;
    @Autowired private FeatureUsageRepository usageRepository;
    @Autowired private DatabasePopulator databasePopulator;

    @Test
    void gatingOffNeverDenies() {
        UUID u = databasePopulator.populateUser("gate-off@test.local");
        var a = ledger.account(u);
        a.setTier(Tier.FREE);
        accountRepository.save(a);
        LocalDate day = LocalDate.of(2026, 12, 16);
        assertThat(gate.use(u, CreditFeature.DEEP_ANSWER, false, "chat:off", day)).isEqualTo(CreditGate.Use.FREE_PASS);
        assertThat(gate.allowsBackground(u, CreditFeature.COUNCIL, day)).isTrue();
        assertThat(ledger.balance(u)).isZero();
        assertThat(usageRepository.findAll()).singleElement().satisfies(r -> assertThat(r.getUsed()).isEqualTo(1));
    }

    @Test
    void newAccountIsProByDefault() {
        UUID u = databasePopulator.populateUser("gate-default@test.local");
        assertThat(gate.tierOf(u)).isEqualTo(Tier.PRO);
    }
}
