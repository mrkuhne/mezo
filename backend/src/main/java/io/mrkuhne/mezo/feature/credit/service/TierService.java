package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import io.mrkuhne.mezo.feature.credit.entity.CreditAccountEntity;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import java.time.Instant;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.458: which tier an account is on now — a running subscription's tier, else a comped tier, else the
 * configured default (D6: Pro for everyone until selling goes live; Free afterwards).
 */
@Service
@RequiredArgsConstructor
public class TierService {

    private final CreditLedgerService ledger;
    private final CreditProperties properties;

    @Transactional
    public Tier tierOf(UUID userId) {
        return tierOf(ledger.account(userId), Instant.now());
    }

    public Tier tierOf(CreditAccountEntity account, Instant now) {
        if (account.getSubscriptionExpiresAt() != null && account.getSubscriptionExpiresAt().isAfter(now)) {
            return account.getTier();
        }
        if (account.isTierComped()) {
            return account.getTier();
        }
        return properties.defaultTier();
    }

    /** True when the tier comes from payment or a comp, not the default. */
    public boolean held(CreditAccountEntity account, Instant now) {
        return account.isTierComped()
                || (account.getSubscriptionExpiresAt() != null && account.getSubscriptionExpiresAt().isAfter(now));
    }
}
