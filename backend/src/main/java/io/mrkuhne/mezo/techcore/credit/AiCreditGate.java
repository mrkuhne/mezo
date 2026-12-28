package io.mrkuhne.mezo.techcore.credit;

import java.time.LocalDate;
import java.util.UUID;

/**
 * mezo-r36n9.458 — the port every AI feature asks before an AI use (paid tiers + Boop credit). It lives in techcore so
 * a feature never imports the credit feature (which listens to their logging events); {@code feature.credit.CreditGate}
 * implements it. A user's action first uses the tier's allowance, then credits after a tap on the priced action
 * ({@code pay}); otherwise {@link CreditRequiredException} carries the 402 body. Background jobs ask
 * {@link #allowsBackground} and never spend.
 */
public interface AiCreditGate {

    enum Use { ALLOWANCE, CREDIT, FREE_PASS }

    /**
     * @param pay       the user tapped the priced action, so credits may be spent
     * @param sourceKey makes a paid use idempotent (a double tap or a retry spends once)
     * @throws CreditRequiredException ALLOWANCE_USED, NOT_ENOUGH_CREDIT or TIER_REQUIRED
     */
    Use use(UUID userId, CreditFeature feature, boolean pay, String sourceKey, LocalDate today);

    /** Whether a background job may run {@code feature} for the user on {@code day}; never spends. */
    boolean allowsBackground(UUID userId, CreditFeature feature, LocalDate day);

    /**
     * Whether the nightly upkeep around the insight search (signals, evaluation; mezo-r36n9.576) runs on {@code day}:
     * the tier's upkeep nights, and every night the search itself may run.
     */
    boolean allowsNightUpkeep(UUID userId, LocalDate day);

    /** False: nothing is refused or spent (rollout); usage is still counted. */
    boolean gatingEnabled();
}
