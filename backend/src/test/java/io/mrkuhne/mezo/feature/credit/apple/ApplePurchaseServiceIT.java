package io.mrkuhne.mezo.feature.credit.apple;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.api.dto.AppleSignedNotification;
import io.mrkuhne.mezo.api.dto.AppleSignedTransaction;
import io.mrkuhne.mezo.api.dto.CreditOverview;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.feature.credit.service.apple.AppleVerifier;
import io.mrkuhne.mezo.feature.credit.service.apple.AppleVerifier.AppleNotification;
import io.mrkuhne.mezo.feature.credit.service.apple.AppleVerifier.AppleTransaction;
import io.mrkuhne.mezo.feature.credit.service.apple.AppleVerifier.AppleVerificationException;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import io.mrkuhne.mezo.feature.credit.service.MonthlyGrantJob;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/** mezo-r36n9.458 Task 10: App Store purchases verified on the server and applied once. */
@TestPropertySource(properties = "mezo.credit.default-tier=FREE")
class ApplePurchaseServiceIT extends ApiIntegrationTest {

    @MockitoBean private AppleVerifier verifier;
    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditAccountRepository accounts;
    @Autowired private PlatformTransactionManager txManager;
    @Autowired private MonthlyGrantJob grantJob;

    // microseconds: the DB column keeps micros, and Linux clocks give nanos (a round-trip would never compare equal)
    private static final Instant FUTURE = Instant.now().plus(30, ChronoUnit.DAYS).truncatedTo(ChronoUnit.MICROS);

    private static AppleTransaction tx(String id, String product, UUID token, Instant expires, Instant revoked) {
        return new AppleTransaction(id, "orig-" + product + "-" + token, product, token, expires, revoked);
    }

    private CreditOverview postTx(RegisteredUser u, String jws) {
        return postForBody("/api/credit/apple/transactions", new AppleSignedTransaction(jws), u.headers(),
                HttpStatus.OK, CreditOverview.class);
    }

    private void notify(String jws, HttpStatus expected) {
        postForBody("/api/credit/apple/notifications", new AppleSignedNotification(jws), null, expected, Void.class);
    }

    @Test
    void packIsCreditedOnce() {
        RegisteredUser u = registerUser("Apple Pack");
        AppleTransaction pack = tx("t-pack-1", "boop.credit.40", u.id(), null, null);
        when(verifier.transaction("jws-pack")).thenReturn(pack);
        when(verifier.notification("n-pack")).thenReturn(new AppleNotification("ONE_TIME_CHARGE", null, pack, null));
        postTx(u, "jws-pack");
        notify("n-pack", HttpStatus.OK);
        postTx(u, "jws-pack");
        assertThat(ledger.balance(u.id())).isEqualTo(400);
    }

    @Test
    void subscribeSetsTierAndGrants() {
        RegisteredUser u = registerUser("Apple Plus");
        when(verifier.transaction("jws-plus")).thenReturn(tx("t-plus-1", "boop.plus.monthly", u.id(), FUTURE, null));
        CreditOverview me = postTx(u, "jws-plus");
        assertThat(me.getTier()).isEqualTo(CreditOverview.TierEnum.PLUS);
        assertThat(me.getBalanceTenths()).isEqualTo(150);
        postTx(u, "jws-plus");
        assertThat(ledger.balance(u.id())).isEqualTo(150);
    }

    @Test
    void expiredFallsToFreeKeepsBalance() {
        RegisteredUser u = registerUser("Apple Expire");
        AppleTransaction plus = tx("t-exp-1", "boop.plus.monthly", u.id(), FUTURE, null);
        when(verifier.transaction("jws-plus")).thenReturn(plus);
        postTx(u, "jws-plus");
        when(verifier.notification("n-expired")).thenReturn(new AppleNotification("EXPIRED", "VOLUNTARY", plus, null));
        notify("n-expired", HttpStatus.OK);
        var account = accounts.findById(u.id()).orElseThrow();
        assertThat(account.getTier()).isEqualTo(Tier.FREE);
        assertThat(account.getBalanceTenths()).isEqualTo(150);
    }

    @Test
    void comppedSurvivesExpiry() {
        RegisteredUser u = registerUser("Apple Comped");
        var account = ledger.account(u.id());
        account.setTier(Tier.PRO);
        account.setTierComped(true);
        accounts.save(account);
        AppleTransaction plus = tx("t-comp-1", "boop.plus.monthly", u.id(), FUTURE, null);
        when(verifier.transaction("jws-plus")).thenReturn(plus);
        postTx(u, "jws-plus");
        when(verifier.notification("n-expired")).thenReturn(new AppleNotification("EXPIRED", null, plus, null));
        notify("n-expired", HttpStatus.OK);
        var after = accounts.findById(u.id()).orElseThrow();
        assertThat(after.getTier()).isEqualTo(Tier.PRO);
        assertThat(after.isTierComped()).isTrue();
    }

    @Test
    void refundBeyondBalanceBecomesDebt() {
        RegisteredUser u = registerUser("Apple Refund");
        AppleTransaction pack = tx("t-ref-1", "boop.credit.40", u.id(), null, null);
        when(verifier.transaction("jws-pack")).thenReturn(pack);
        postTx(u, "jws-pack");
        ledger.post(u.id(), CreditKind.SPEND, 300, null, "test:spend");
        AppleTransaction refunded = tx("t-ref-1", "boop.credit.40", u.id(), null, Instant.now());
        when(verifier.notification("n-refund")).thenReturn(new AppleNotification("REFUND", null, refunded, null));
        notify("n-refund", HttpStatus.OK);
        var account = accounts.findById(u.id()).orElseThrow();
        assertThat(account.getBalanceTenths()).isZero();
        assertThat(account.getDebtTenths()).isEqualTo(300);
    }

    @Test
    void theNightJobDoesNotGrantTheFirstMonthAgain() {
        // review minor 4: a first purchase before 04:10 got the upgrade grant and then the job's grant the same day
        RegisteredUser u = registerUser("Apple Night");
        when(verifier.transaction("jws-night")).thenReturn(tx("t-night-1", "boop.plus.monthly", u.id(), FUTURE, null));
        postTx(u, "jws-night");
        assertThat(ledger.balance(u.id())).isEqualTo(150);
        grantJob.grant(CreditDays.today());
        assertThat(ledger.balance(u.id())).isEqualTo(150);
    }

    @Test
    void aReversedPackRefundCreditsAgain() {
        // review minor 6
        RegisteredUser u = registerUser("Apple Reversed");
        AppleTransaction pack = tx("t-rev-1", "boop.credit.40", u.id(), null, null);
        when(verifier.transaction("jws-rev")).thenReturn(pack);
        postTx(u, "jws-rev");
        when(verifier.notification("n-refund")).thenReturn(new AppleNotification("REFUND", null, pack, null));
        notify("n-refund", HttpStatus.OK);
        assertThat(ledger.balance(u.id())).isZero();
        when(verifier.notification("n-reversed")).thenReturn(new AppleNotification("REFUND_REVERSED", null, pack, null));
        notify("n-reversed", HttpStatus.OK);
        notify("n-reversed", HttpStatus.OK);
        assertThat(ledger.balance(u.id())).isEqualTo(400);
    }

    @Test
    void foreignTokenCreditsItsOwner() {
        // review finding 5: a pack bought on account A and redelivered while B is signed in still reaches A
        RegisteredUser a = registerUser("Apple Owner A");
        RegisteredUser b = registerUser("Apple Signed B");
        when(verifier.transaction("jws-a")).thenReturn(tx("t-for-1", "boop.credit.40", a.id(), null, null));
        postTx(b, "jws-a");
        assertThat(ledger.balance(a.id())).isEqualTo(400);
        assertThat(ledger.balance(b.id())).isZero();
    }

    @Test
    void unknownTokenIsIgnored() {
        // review finding 7: a token of no user here (a dev build's sandbox purchase) answers 200, not 500
        AppleTransaction stranger = tx("t-unk-1", "boop.credit.40", UUID.randomUUID(), null, null);
        when(verifier.notification("n-unknown")).thenReturn(new AppleNotification("ONE_TIME_CHARGE", null, stranger, null));
        notify("n-unknown", HttpStatus.OK);
    }

    @Test
    void aStaleExpiryKeepsTheNewPeriod() {
        // review finding 1: Apple retries an old period's EXPIRED after the user resubscribed
        RegisteredUser u = registerUser("Apple Stale");
        AppleTransaction old = tx("t-st-1", "boop.plus.monthly", u.id(), FUTURE, null);
        AppleTransaction renewed = new AppleTransaction("t-st-2", old.originalTransactionId(), "boop.plus.monthly", u.id(),
                FUTURE.plus(30, ChronoUnit.DAYS), null);
        when(verifier.transaction("jws-old")).thenReturn(old);
        when(verifier.transaction("jws-new")).thenReturn(renewed);
        postTx(u, "jws-old");
        postTx(u, "jws-new");
        postTx(u, "jws-old");
        when(verifier.notification("n-old-expired")).thenReturn(new AppleNotification("EXPIRED", null, old, null));
        notify("n-old-expired", HttpStatus.OK);
        var account = accounts.findById(u.id()).orElseThrow();
        assertThat(account.getTier()).isEqualTo(Tier.PLUS);
        assertThat(account.getSubscriptionExpiresAt()).isEqualTo(renewed.expiresAt());
    }

    @Test
    void aDowngradeRenewalTakesTheLowerTier() {
        RegisteredUser u = registerUser("Apple Down");
        AppleTransaction pro = tx("t-dn-1", "boop.pro.monthly", u.id(), FUTURE, null);
        AppleTransaction plus = new AppleTransaction("t-dn-2", pro.originalTransactionId(), "boop.plus.monthly", u.id(),
                FUTURE.plus(30, ChronoUnit.DAYS), null);
        when(verifier.transaction("jws-pro")).thenReturn(pro);
        when(verifier.transaction("jws-plus-renewal")).thenReturn(plus);
        postTx(u, "jws-pro");
        postTx(u, "jws-plus-renewal");
        assertThat(accounts.findById(u.id()).orElseThrow().getTier()).isEqualTo(Tier.PLUS);
    }

    @Test
    void aPostOverAStaleReadKeepsTheOtherChange() {
        // review finding 3: the account read before another transaction changed the balance must not write it back
        RegisteredUser u = registerUser("Apple Stale Read");
        ledger.account(u.id()); // the row exists before the two transactions race (no insert lock held)
        TransactionTemplate outer = new TransactionTemplate(txManager);
        TransactionTemplate inner = new TransactionTemplate(txManager);
        inner.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        outer.executeWithoutResult(s -> {
            ledger.account(u.id());
            inner.executeWithoutResult(t -> ledger.post(u.id(), CreditKind.EARN, 10, null, "test:inner"));
            ledger.post(u.id(), CreditKind.EARN, 5, null, "test:outer");
        });
        assertThat(ledger.balance(u.id())).isEqualTo(15);
    }


    @Test
    void unverifiedNotificationRejected() {
        when(verifier.notification(anyString())).thenThrow(new AppleVerificationException());
        notify("forged", HttpStatus.BAD_REQUEST);
    }
}
