package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.techcore.credit.CreditDenial;
import io.mrkuhne.mezo.techcore.credit.CreditRequiredException;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.458 spec §4.2/§4.6: allowance first, then credits after a tap; background never spends. */
@TestPropertySource(properties = {"mezo.credit.gating-enabled=true", "mezo.credit.default-tier=FREE"})
class CreditGateIT extends AbstractIntegrationTest {

    private static final LocalDate WEDNESDAY = LocalDate.of(2026, 12, 16);

    @Autowired private CreditGate gate;
    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditAccountRepository accountRepository;
    @Autowired private DatabasePopulator databasePopulator;

    private UUID user(String email, Tier tier) {
        UUID u = databasePopulator.populateUser(email);
        var a = ledger.account(u);
        a.setTier(tier);
        a.setTierComped(tier != Tier.FREE);
        a.setCycleAnchor(LocalDate.of(2026, 12, 1));
        accountRepository.save(a);
        return u;
    }

    @Test
    void allowanceFirst() {
        UUID u = user("gate-a@test.local", Tier.PLUS);
        ledger.post(u, CreditKind.EARN, 20, null, "earn:meal:a");
        assertThat(gate.use(u, CreditFeature.DEEP_ANSWER, false, "chat:1", WEDNESDAY)).isEqualTo(CreditGate.Use.ALLOWANCE);
        assertThat(ledger.balance(u)).isEqualTo(20);
    }

    @Test
    void payWhenUsedUp() {
        UUID u = user("gate-b@test.local", Tier.FREE);
        ledger.post(u, CreditKind.EARN, 20, null, "earn:meal:b");
        assertThat(gate.use(u, CreditFeature.DEEP_ANSWER, true, "deepen:b", WEDNESDAY)).isEqualTo(CreditGate.Use.CREDIT);
        assertThat(ledger.balance(u)).isEqualTo(10);
    }

    @Test
    void usedUpWithoutPayIs402() {
        UUID u = user("gate-c@test.local", Tier.FREE);
        ledger.post(u, CreditKind.EARN, 20, null, "earn:meal:c");
        assertThatThrownBy(() -> gate.use(u, CreditFeature.DEEP_ANSWER, false, "chat:c", WEDNESDAY))
                .isInstanceOf(CreditRequiredException.class)
                .satisfies(e -> assertThat(((CreditRequiredException) e).denial())
                        .isEqualTo(new CreditDenial("ALLOWANCE_USED", "DEEP_ANSWER", 10, 20)));
        assertThat(ledger.balance(u)).isEqualTo(20);
    }

    @Test
    void featureWithoutPriceIsTierRequired() {
        UUID u = user("gate-d@test.local", Tier.FREE);
        assertThatThrownBy(() -> gate.use(u, CreditFeature.MAIL_ITEM, true, "mail:d", WEDNESDAY))
                .isInstanceOf(CreditRequiredException.class)
                .satisfies(e -> assertThat(((CreditRequiredException) e).denial().reason()).isEqualTo("TIER_REQUIRED"));
    }

    @Test
    void freeHasNoCouncilUnlessBought() {
        UUID u = user("gate-e@test.local", Tier.FREE);
        assertThat(gate.allowsBackground(u, CreditFeature.COUNCIL, WEDNESDAY)).isFalse();
        ledger.post(u, CreditKind.EARN, 10, null, "earn:meal:e");
        gate.buyExtra(u, CreditFeature.COUNCIL, WEDNESDAY);
        assertThat(gate.allowsBackground(u, CreditFeature.COUNCIL, WEDNESDAY)).isTrue();
        assertThat(ledger.balance(u)).isEqualTo(5);
    }

    @Test
    void plusCouncilOnItsDays() {
        UUID u = user("gate-f@test.local", Tier.PLUS);
        assertThat(gate.allowsBackground(u, CreditFeature.COUNCIL, WEDNESDAY)).isTrue();
        assertThat(gate.allowsBackground(u, CreditFeature.COUNCIL, WEDNESDAY.plusDays(1))).isFalse();
        assertThat(gate.allowsBackground(u, CreditFeature.NIGHT_SEARCH, LocalDate.of(2026, 12, 20))).isTrue();
    }
}
