package io.mrkuhne.mezo.feature.credit.service;

/**
 * mezo-r36n9.458 spec §4.6: why a gated action was refused — the 402 body. {@code reason} is ALLOWANCE_USED,
 * NOT_ENOUGH_CREDIT or TIER_REQUIRED; amounts are tenths.
 */
public record CreditDenial(String reason, String feature, int priceTenths, int balanceTenths) {
}
