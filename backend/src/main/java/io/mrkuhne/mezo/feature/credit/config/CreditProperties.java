package io.mrkuhne.mezo.feature.credit.config;

import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.techcore.credit.Period;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.util.Map;
import java.util.Set;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * mezo-r36n9.458: paid tiers + Boop credit (spec {@code 2026-12-14-boop-fizetos-szintek-kredit-design.md} §4). Every
 * number the owner may tune lives here; the app reads them from {@code GET /api/credit/me}. Credits are integer tenths.
 */
@Validated
@ConfigurationProperties(prefix = "mezo.credit")
public record CreditProperties(
    /** False: every gate answers "allowed" and nothing is spent; usage is still counted (rollout §4.7). */
    boolean gatingEnabled,
    /** The tier of an account with no active subscription and no comped tier (D6: PRO until selling goes live). */
    @NotNull Tier defaultTier,
    /** False: the app hides buying (until the owner's App Store Connect tasks are done). */
    boolean storeEnabled,
    @NotNull @Valid Map<Tier, TierRule> tiers,
    /** What one use costs beyond the allowance, in tenths; a feature with no price cannot be bought. */
    @NotNull Map<CreditFeature, Integer> priceTenths,
    /** One credit pack (`boop.credit.40`), in tenths. */
    @Min(1) int packTenths,
    @NotNull @Valid Earn earn,
    /** The per-tier USD fuse that replaces the silent 30 USD cap (spec §4.5). */
    @NotNull Map<Tier, BigDecimal> fuseUsd,
    /** The App Store side (Task 10); absent = nothing can be verified, every purchase post answers 400. */
    @Valid Apple apple
) {

    /**
     * The app as App Store Connect knows it. {@code environment}: Sandbox | Production | Xcode; {@code acceptXcode}
     * lets a local StoreKit-configuration purchase through (dev profile only).
     */
    public record Apple(String bundleId, Long appAppleId, String environment, boolean acceptXcode) {
    }

    /** One tier's rules. */
    public record TierRule(
        int priceHuf,
        @Min(0) int grantTenths,
        @Min(0) int ceilingTenths,
        /** Uses per period; −1 = unlimited, absent = 0. */
        Map<CreditFeature, Integer> allowance,
        /** A feature whose period differs from its default for this tier. */
        Map<CreditFeature, Period> periodOverride,
        /** The days the council runs for this tier. */
        Set<DayOfWeek> councilDays,
        /** The nights the insight search runs for this tier. */
        Set<DayOfWeek> nightSearchDays,
        /** WEEKLY | BIWEEKLY | MONTHLY. */
        @NotNull String factMergeCadence
    ) {
        public int allowanceOf(CreditFeature feature) {
            return allowance == null ? 0 : allowance.getOrDefault(feature, 0);
        }

        public Period periodOf(CreditFeature feature) {
            return periodOverride == null ? feature.defaultPeriod()
                    : periodOverride.getOrDefault(feature, feature.defaultPeriod());
        }

        public Set<DayOfWeek> councilDays() {
            return councilDays == null ? Set.of() : councilDays;
        }

        public Set<DayOfWeek> nightSearchDays() {
            return nightSearchDays == null ? Set.of() : nightSearchDays;
        }
    }

    /** Earning for manual logs (spec §4.4): per kind the reward and the daily count cap, plus the daily ceiling. */
    public record Earn(
        @NotNull Map<String, Integer> tenths,
        @NotNull Map<String, Integer> maxPerDay,
        @Min(0) int dailyCeilingTenths
    ) {
    }

    public TierRule rule(Tier tier) {
        return tiers.get(tier);
    }

    /** The price in tenths, or 0 when the feature cannot be bought. */
    public int priceOf(CreditFeature feature) {
        return priceTenths.getOrDefault(feature, 0);
    }
}
