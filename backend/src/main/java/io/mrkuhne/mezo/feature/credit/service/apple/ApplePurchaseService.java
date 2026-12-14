package io.mrkuhne.mezo.feature.credit.service.apple;

import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import io.mrkuhne.mezo.feature.credit.entity.CreditAccountEntity;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.feature.credit.service.TierService;
import io.mrkuhne.mezo.feature.credit.service.apple.AppleVerifier.AppleNotification;
import io.mrkuhne.mezo.feature.credit.service.apple.AppleVerifier.AppleTransaction;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import io.mrkuhne.mezo.techcore.credit.Period;
import io.mrkuhne.mezo.feature.credit.service.CreditPeriods;
import java.time.Instant;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.458 Task 10: App Store purchases applied to the credit account. The app posts each transaction it
 * verified, Apple sends server notifications; both land here, idempotent per transaction (source keys), so the same
 * purchase arriving twice changes the balance once.
 *
 * <ul>
 *   <li>Subscription bought or renewed → its tier, expiry and original transaction id; an upgrade grants at once.</li>
 *   <li>A lower tier chosen for the next period → stored as pending, applied on the renewal.</li>
 *   <li>Expired or refunded subscription → Free unless the tier is comped; the balance stays.</li>
 *   <li>Pack → BUY 400 tenths; a refunded pack → REFUND up to the balance, the rest becomes debt.</li>
 * </ul>
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ApplePurchaseService {

    public static final String PACK = "boop.credit.40";
    static final Map<String, Tier> SUBSCRIPTIONS = Map.of("boop.plus.monthly", Tier.PLUS, "boop.pro.monthly", Tier.PRO);
    private static final Set<String> ENDED = Set.of("EXPIRED", "GRACE_PERIOD_EXPIRED", "REFUND", "REVOKE");

    private final AppleVerifier verifier;
    private final CreditLedgerService ledger;
    private final CreditAccountRepository accounts;
    private final TierService tiers;
    private final CreditProperties properties;

    /** A transaction the app verified with StoreKit; it must belong to this user (app account token). */
    @Transactional
    public void fromApp(UUID userId, String signedTransaction) {
        AppleTransaction tx = verifier.transaction(signedTransaction);
        // review finding 5: the verified token names who paid — a purchase redelivered while another account is
        // signed in still reaches its buyer (the app finishes it either way)
        UUID owner = tx.appAccountToken() != null ? tx.appAccountToken() : userId;
        if (!owner.equals(userId) && !accounts.userExists(owner)) {
            log.warn("apple transaction {} carries an unknown account token; ignored", tx.transactionId());
            return;
        }
        apply(owner, tx.revokedAt() != null ? "REFUND" : "APP", tx, null);
    }

    /** One App Store Server Notification V2. Unverifiable → {@link AppleVerifier.AppleVerificationException}. */
    @Transactional
    public void fromNotification(String signedPayload) {
        AppleNotification n = verifier.notification(signedPayload);
        AppleTransaction tx = n.transaction();
        if (tx == null) {
            return;
        }
        Optional<UUID> owner = Optional.ofNullable(tx.appAccountToken())
                .or(() -> accounts.findFirstByAppleOriginalTransactionId(tx.originalTransactionId())
                        .map(CreditAccountEntity::getUserId));
        if (owner.isEmpty() || !accounts.userExists(owner.get())) {
            // review finding 7: answered 200 so Apple does not retry for days
            log.warn("apple notification {} for transaction {} has no known account; ignored", n.type(), tx.transactionId());
            return;
        }
        apply(owner.get(), n.type(), tx, n.autoRenewProductId());
    }

    private void apply(UUID userId, String type, AppleTransaction tx, String nextProduct) {
        if (PACK.equals(tx.productId())) {
            if ("REFUND_REVERSED".equals(type)) {
                // review minor 6: Apple took the refund back — the pack's credit returns, once, only after a refund
                if (ledger.posted(userId, "refund:" + tx.transactionId())) {
                    ledger.post(userId, CreditKind.ADJUST, properties.packTenths(), null,
                            "refund-reversed:" + tx.transactionId());
                }
                return;
            }
            if (tx.revokedAt() != null || "REFUND".equals(type)) {
                ledger.post(userId, CreditKind.REFUND, properties.packTenths(), null, "refund:" + tx.transactionId());
            } else {
                ledger.post(userId, CreditKind.BUY, properties.packTenths(), null, "buy:" + tx.transactionId());
            }
            return;
        }
        Tier bought = SUBSCRIPTIONS.get(tx.productId());
        if (bought == null) {
            log.warn("apple product {} is not one of ours; ignored", tx.productId());
            return;
        }
        CreditAccountEntity account = ledger.lockedAccount(userId);
        Instant now = Instant.now();
        if ("DID_CHANGE_RENEWAL_PREF".equals(type)) {
            account.setPendingTier(nextProduct == null ? null : SUBSCRIPTIONS.get(nextProduct));
            accounts.save(account);
            return;
        }
        // review finding 1: an older period's event (a retried notification, a redelivered renewal) never moves the
        // expiry back and never ends the newer period
        Instant stored = account.getSubscriptionExpiresAt();
        if (tx.expiresAt() != null && stored != null && tx.expiresAt().isBefore(stored)) {
            log.info("apple {} for an older period of {} ignored", type, tx.originalTransactionId());
            return;
        }
        boolean newPeriod = stored == null || (tx.expiresAt() != null && tx.expiresAt().isAfter(stored));
        if (ENDED.contains(type) || tx.revokedAt() != null
                || (tx.expiresAt() != null && !tx.expiresAt().isAfter(now))) {
            end(account);
            return;
        }
        Tier before = tiers.tierOf(account, now);
        boolean wasPaying = account.getSubscriptionExpiresAt() != null && account.getSubscriptionExpiresAt().isAfter(now);
        Tier next = bought;
        if (wasPaying && !newPeriod && bought.ordinal() < account.getTier().ordinal() && !"DID_RENEW".equals(type)) {
            // a downgrade chosen mid-period takes effect at the renewal (its new period applies it)
            account.setPendingTier(bought);
            next = account.getTier();
        } else {
            account.setPendingTier(null);
        }
        account.setSubscriptionProduct(tx.productId());
        account.setSubscriptionExpiresAt(tx.expiresAt());
        account.setAppleOriginalTransactionId(tx.originalTransactionId());
        // a comped tier is never lowered by a purchase (tier_comped itself stays as it is)
        if (!account.isTierComped() || next.ordinal() > account.getTier().ordinal()) {
            account.setTier(next);
        }
        if (account.getCycleAnchor() == null || !wasPaying) {
            account.setCycleAnchor(CreditDays.today());
        }
        accounts.save(account);
        Tier after = tiers.tierOf(account, now);
        if (after.ordinal() > before.ordinal()) {
            CreditProperties.TierRule rule = properties.rule(after);
            int room = Math.max(0, rule.ceilingTenths() - account.getBalanceTenths());
            int grant = Math.min(rule.grantTenths(), room);
            if (grant > 0) {
                // review minor 4: a first subscription's grant is this cycle's grant, so the night job does not pay
                // it again; an upgrade mid-cycle (Plus → Pro) gets the new tier's grant on top
                String key = wasPaying ? "grant:upgrade:" + tx.transactionId()
                        : "grant:" + CreditPeriods.start(Period.MONTH, account.getCycleAnchor(), CreditDays.today());
                ledger.post(userId, CreditKind.GRANT, grant, null, key);
            }
        }
    }

    private void end(CreditAccountEntity account) {
        account.setPendingTier(null);
        if (!account.isTierComped()) {
            account.setTier(Tier.FREE);
        }
        accounts.save(account);
    }
}
