package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.api.dto.CreditAllowance;
import io.mrkuhne.mezo.api.dto.CreditOverview;
import io.mrkuhne.mezo.api.dto.CreditPrice;
import io.mrkuhne.mezo.api.dto.CreditTierRow;
import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import io.mrkuhne.mezo.feature.credit.entity.CreditAccountEntity;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.techcore.credit.Period;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** mezo-r36n9.458: what the app shows — the header counter, Keretem and the tier chooser read this one object. */
@Service
@RequiredArgsConstructor
public class CreditOverviewService {

    private final CreditProperties properties;
    private final CreditLedgerService ledger;
    private final TierService tierService;
    private final AllowanceService allowances;

    @Transactional
    public CreditOverview overview(UUID userId, LocalDate today) {
        CreditAccountEntity account = ledger.account(userId);
        Instant now = Instant.now();
        Tier tier = tierService.tierOf(account, now);
        CreditProperties.TierRule rule = properties.rule(tier);
        boolean subscribed = account.getSubscriptionExpiresAt() != null && account.getSubscriptionExpiresAt().isAfter(now);
        List<CreditAllowance> rows = new ArrayList<>();
        for (CreditFeature feature : CreditFeature.values()) {
            if (feature == CreditFeature.COUNCIL || feature == CreditFeature.NIGHT_SEARCH
                    || feature == CreditFeature.FACT_MERGE) {
                continue;
            }
            AllowanceService.Allowance a = allowances.status(userId, feature, today);
            rows.add(CreditAllowance.builder().feature(feature.name()).used(a.used()).total(a.total())
                    .resetsOn(a.resetsOn()).build());
        }
        rows.add(backgroundRow(userId, CreditFeature.COUNCIL, rule.councilDays().size(), today, account));
        rows.add(backgroundRow(userId, CreditFeature.NIGHT_SEARCH, rule.nightSearchDays().size(), today, account));
        List<CreditPrice> prices = properties.priceTenths().entrySet().stream()
                .map(e -> CreditPrice.builder().feature(e.getKey().name()).priceTenths(e.getValue()).build()).toList();
        List<CreditTierRow> tiers = new ArrayList<>();
        for (Tier t : Tier.values()) {
            CreditProperties.TierRule r = properties.rule(t);
            Map<String, Integer> allowance = new LinkedHashMap<>();
            if (r.allowance() != null) {
                r.allowance().forEach((f, n) -> allowance.put(f.name(), n));
            }
            tiers.add(CreditTierRow.builder().tier(CreditTierRow.TierEnum.fromValue(t.name())).priceHuf(r.priceHuf())
                    .grantTenths(r.grantTenths()).ceilingTenths(r.ceilingTenths()).allowance(allowance)
                    .councilDaysPerWeek(r.councilDays().size()).nightSearchDaysPerWeek(r.nightSearchDays().size())
                    .build());
        }
        int balance = account.getBalanceTenths();
        int nextGrant = Math.min(rule.grantTenths(), Math.max(0, rule.ceilingTenths() - balance));
        return CreditOverview.builder().tier(CreditOverview.TierEnum.fromValue(tier.name())).comped(!subscribed)
                .balanceTenths(balance).debtTenths(account.getDebtTenths()).nextGrantTenths(nextGrant)
                .ceilingTenths(rule.ceilingTenths()).gatingEnabled(properties.gatingEnabled())
                .storeEnabled(properties.storeEnabled()).packTenths(properties.packTenths())
                .allowances(rows).prices(prices).tiers(tiers)
                .renewsOn(tier == Tier.FREE ? null : CreditPeriods.next(Period.MONTH, account.getCycleAnchor(), today))
                .build();
    }

    /** A background feature shown as nights / evenings per week, with whether today's was bought. */
    private CreditAllowance backgroundRow(UUID userId, CreditFeature feature, int perWeek, LocalDate today,
            CreditAccountEntity account) {
        int bought = allowances.hasExtra(userId, feature, today) ? 1 : 0;
        return CreditAllowance.builder().feature(feature.name()).used(bought).total(perWeek == 7 ? -1 : perWeek)
                .resetsOn(CreditPeriods.next(Period.WEEK, account.getCycleAnchor(), today)).build();
    }
}
