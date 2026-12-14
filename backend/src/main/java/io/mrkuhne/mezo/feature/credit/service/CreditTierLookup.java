package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.llmlog.service.ActorTierLookup;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** mezo-r36n9.458 §4.5: the account's tier fuse for the USD cap. Read-only: a missing account is the default tier. */
@Component
@RequiredArgsConstructor
public class CreditTierLookup implements ActorTierLookup {

    private final CreditAccountRepository accounts;
    private final TierService tierService;
    private final CreditProperties properties;

    @Override
    public Optional<ActorFuse> fuseFor(UUID actorId) {
        Tier tier = accounts.findById(actorId).map(a -> tierService.tierOf(a, Instant.now()))
                .orElse(properties.defaultTier());
        BigDecimal usd = properties.fuseUsd() == null ? null : properties.fuseUsd().get(tier);
        return usd == null ? Optional.empty() : Optional.of(new ActorFuse(tier.name(), usd));
    }
}
