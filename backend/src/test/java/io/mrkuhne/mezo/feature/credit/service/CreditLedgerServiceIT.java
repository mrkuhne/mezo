package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.techcore.credit.CreditDenial;
import io.mrkuhne.mezo.techcore.credit.CreditRequiredException;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.repository.CreditLedgerRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** mezo-r36n9.458 spec §4.6 ledger invariants: idempotent per source, never below zero, debt paid first. */
class CreditLedgerServiceIT extends AbstractIntegrationTest {

    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditLedgerRepository ledgerRepository;
    @Autowired private CreditAccountRepository accountRepository;
    @Autowired private DatabasePopulator databasePopulator;

    @Test
    void grantThenSpend() {
        UUID u = databasePopulator.populateUser("ledger-a@test.local");
        ledger.post(u, CreditKind.GRANT, 150, null, "grant:2026-12-14");
        assertThat(ledger.post(u, CreditKind.SPEND, 10, CreditFeature.DEEP_ANSWER, "deepen:m1")).isEqualTo(140);
        assertThat(ledger.balance(u)).isEqualTo(140);
    }

    @Test
    void doubleSpendIsOneRow() {
        UUID u = databasePopulator.populateUser("ledger-b@test.local");
        ledger.post(u, CreditKind.GRANT, 150, null, "grant:2026-12-14");
        ledger.post(u, CreditKind.SPEND, 10, CreditFeature.DEEP_ANSWER, "deepen:m1");
        assertThat(ledger.post(u, CreditKind.SPEND, 10, CreditFeature.DEEP_ANSWER, "deepen:m1")).isEqualTo(140);
        assertThat(ledgerRepository.count()).isEqualTo(2);
    }

    @Test
    void spendBelowZeroRefused() {
        UUID u = databasePopulator.populateUser("ledger-c@test.local");
        ledger.post(u, CreditKind.EARN, 9, null, "earn:meal:x");
        assertThatThrownBy(() -> ledger.post(u, CreditKind.SPEND, 10, CreditFeature.DEEP_ANSWER, "deepen:m2"))
                .isInstanceOf(CreditRequiredException.class)
                .satisfies(e -> {
                    CreditDenial d = ((CreditRequiredException) e).denial();
                    assertThat(d.reason()).isEqualTo("NOT_ENOUGH_CREDIT");
                    assertThat(d.priceTenths()).isEqualTo(10);
                    assertThat(d.balanceTenths()).isEqualTo(9);
                });
        assertThat(ledger.balance(u)).isEqualTo(9);
        assertThat(ledgerRepository.existsByCreatedByAndSourceKey(u, "deepen:m2")).isFalse();
    }

    @Test
    void debtIsPaidFirst() {
        UUID u = databasePopulator.populateUser("ledger-d@test.local");
        var account = ledger.account(u);
        account.setDebtTenths(30);
        accountRepository.save(account);
        assertThat(ledger.post(u, CreditKind.EARN, 10, null, "earn:meal:y")).isZero();
        assertThat(accountRepository.findById(u).orElseThrow().getDebtTenths()).isEqualTo(20);
    }

    @Test
    void concurrentSpendsNeverGoNegative() throws Exception {
        UUID u = databasePopulator.populateUser("ledger-e@test.local");
        ledger.post(u, CreditKind.EARN, 15, null, "earn:meal:z");
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<Boolean>> results = new ArrayList<>();
        for (int i = 0; i < 2; i++) {
            String key = "deepen:c" + i;
            Callable<Boolean> spend = () -> {
                go.await();
                try {
                    ledger.post(u, CreditKind.SPEND, 10, CreditFeature.DEEP_ANSWER, key);
                    return true;
                } catch (CreditRequiredException e) {
                    return false;
                }
            };
            results.add(pool.submit(spend));
        }
        go.countDown();
        int ok = 0;
        for (Future<Boolean> f : results) {
            ok += f.get() ? 1 : 0;
        }
        pool.shutdown();
        assertThat(ok).isEqualTo(1);
        assertThat(ledger.balance(u)).isEqualTo(5);
    }
}
