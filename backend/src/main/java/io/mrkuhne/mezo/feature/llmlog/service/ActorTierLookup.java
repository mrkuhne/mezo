package io.mrkuhne.mezo.feature.llmlog.service;

import java.math.BigDecimal;
import java.util.Optional;
import java.util.UUID;

/**
 * mezo-r36n9.458 spec §4.5: the per-tier safety fuse. The USD cap is no longer one number for everyone: each account's
 * fuse comes from its tier. Owned here (the consumer); the credit feature implements it, so llmlog never imports
 * credit. Empty = no tier known, the configured {@code hard-cap-usd} stands.
 */
public interface ActorTierLookup {

    /** The account's tier name (metric label) and its fuse in USD over the budget's rolling window. */
    record ActorFuse(String tier, BigDecimal usd) {
    }

    Optional<ActorFuse> fuseFor(UUID actorId);
}
