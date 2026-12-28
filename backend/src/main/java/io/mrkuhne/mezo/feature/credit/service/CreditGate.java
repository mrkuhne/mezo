package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import io.mrkuhne.mezo.techcore.credit.CreditDenial;
import io.mrkuhne.mezo.techcore.credit.CreditRequiredException;
import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import java.time.LocalDate;
import java.time.temporal.IsoFields;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/**
 * mezo-r36n9.458 — the one class other features call before an AI use (spec §4.2/§4.6). A user's action first uses
 * the tier's allowance; when that is gone it costs credits, but only when the user tapped the priced action
 * ({@code pay}); otherwise a {@link CreditRequiredException} carries the 402 body. Background jobs ask
 * {@link #allowsBackground} and never spend. With {@code mezo.credit.gating-enabled=false} nothing is refused or spent,
 * but usage is still counted.
 */
@Service
@RequiredArgsConstructor
public class CreditGate implements AiCreditGate {

    private final CreditProperties properties;
    private final AllowanceService allowances;
    private final CreditLedgerService ledger;
    private final TierService tierService;

    public Tier tierOf(UUID userId) {
        return tierService.tierOf(userId);
    }

    @Override
    public boolean gatingEnabled() {
        return properties.gatingEnabled();
    }

    /**
     * @param pay       the user tapped the priced action, so credits may be spent
     * @param sourceKey makes a paid use idempotent (a double tap or a retry spends once)
     */
    @Override
    public Use use(UUID userId, CreditFeature feature, boolean pay, String sourceKey, LocalDate today) {
        if (!properties.gatingEnabled()) {
            allowances.count(userId, feature, today);
            return Use.FREE_PASS;
        }
        if (allowances.tryConsume(userId, feature, today)) {
            return Use.ALLOWANCE;
        }
        int price = properties.priceOf(feature);
        if (price == 0) {
            throw new CreditRequiredException(
                    new CreditDenial("TIER_REQUIRED", feature.name(), 0, ledger.balance(userId)));
        }
        if (!pay) {
            throw new CreditRequiredException(
                    new CreditDenial("ALLOWANCE_USED", feature.name(), price, ledger.balance(userId)));
        }
        ledger.post(userId, CreditKind.SPEND, price, feature, sourceKey);
        return Use.CREDIT;
    }

    @Override
    public boolean allowsBackground(UUID userId, CreditFeature feature, LocalDate day) {
        if (!properties.gatingEnabled()) {
            return true;
        }
        // the search runs at 03:40, so a night bought during a day is the run of the next dawn (mezo-r36n9.576)
        LocalDate boughtOn = feature == CreditFeature.NIGHT_SEARCH ? day.minusDays(1) : day;
        if (allowances.hasExtra(userId, feature, boughtOn)) {
            return true;
        }
        CreditProperties.TierRule rule = properties.rule(tierService.tierOf(userId));
        return switch (feature) {
            case COUNCIL -> rule.councilDays().contains(day.getDayOfWeek());
            case NIGHT_SEARCH -> rule.nightSearchDays().contains(day.getDayOfWeek());
            case FACT_MERGE -> switch (rule.factMergeCadence()) {
                case "WEEKLY" -> true;
                case "BIWEEKLY" -> day.get(IsoFields.WEEK_OF_WEEK_BASED_YEAR) % 2 == 0;
                default -> day.getDayOfMonth() <= 7;
            };
            default -> rule.allowanceOf(feature) != 0;
        };
    }

    @Override
    public boolean allowsNightUpkeep(UUID userId, LocalDate day) {
        return allowsBackground(userId, CreditFeature.NIGHT_SEARCH, day)
                || properties.rule(tierService.tierOf(userId)).nightUpkeepDays().contains(day.getDayOfWeek());
    }

    /** Buys one extra background run (a council evening, the coming night's search) on {@code day}. */
    public void buyExtra(UUID userId, CreditFeature feature, LocalDate day) {
        int price = properties.priceOf(feature);
        if (price == 0) {
            throw new CreditRequiredException(
                    new CreditDenial("TIER_REQUIRED", feature.name(), 0, ledger.balance(userId)));
        }
        ledger.post(userId, CreditKind.SPEND, price, feature, "extra:" + feature.name() + ":" + day);
        allowances.markExtra(userId, feature, day);
    }
}
