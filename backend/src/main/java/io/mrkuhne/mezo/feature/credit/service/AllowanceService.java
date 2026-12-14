package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import io.mrkuhne.mezo.feature.credit.entity.CreditAccountEntity;
import io.mrkuhne.mezo.feature.credit.entity.CreditFeature;
import io.mrkuhne.mezo.feature.credit.entity.FeatureUsageEntity;
import io.mrkuhne.mezo.feature.credit.entity.Period;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.FeatureUsageRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** mezo-r36n9.458 spec §4.1/§4.6: a tier's allowance per feature and period, counted in {@code feature_usage}. */
@Service
@RequiredArgsConstructor
public class AllowanceService {

    /** {@code total} −1 = unlimited. */
    public record Allowance(int used, int total, LocalDate resetsOn) {
    }

    private final FeatureUsageRepository usageRepository;
    private final CreditLedgerService ledger;
    private final TierService tierService;
    private final CreditProperties properties;

    @Transactional
    public Allowance status(UUID userId, CreditFeature feature, LocalDate today) {
        CreditAccountEntity account = ledger.account(userId);
        Tier tier = tierService.tierOf(account, Instant.now());
        Period period = properties.rule(tier).periodOf(feature);
        LocalDate start = CreditPeriods.start(period, account.getCycleAnchor(), today);
        int used = usageRepository.findByCreatedByAndFeatureAndPeriodStart(userId, feature, start)
                .map(FeatureUsageEntity::getUsed).orElse(0);
        return new Allowance(used, properties.rule(tier).allowanceOf(feature),
                CreditPeriods.next(period, account.getCycleAnchor(), today));
    }

    /** One use from the allowance; false when it is used up. */
    @Transactional
    public boolean tryConsume(UUID userId, CreditFeature feature, LocalDate today) {
        CreditAccountEntity account = ledger.account(userId);
        Tier tier = tierService.tierOf(account, Instant.now());
        int total = properties.rule(tier).allowanceOf(feature);
        if (total == 0) {
            return false;
        }
        LocalDate start = periodStart(account, tier, feature, today);
        usageRepository.createIfMissing(userId, feature.name(), start, Instant.now());
        return usageRepository.consume(userId, feature.name(), start, total, Instant.now()) == 1;
    }

    /** Counts a use without a limit (gating off: the counters still move). */
    @Transactional
    public void count(UUID userId, CreditFeature feature, LocalDate today) {
        CreditAccountEntity account = ledger.account(userId);
        LocalDate start = periodStart(account, tierService.tierOf(account, Instant.now()), feature, today);
        usageRepository.createIfMissing(userId, feature.name(), start, Instant.now());
        usageRepository.consume(userId, feature.name(), start, -1, Instant.now());
    }

    /** Marks one bought extra for the period containing {@code day} (idempotent). */
    @Transactional
    public void markExtra(UUID userId, CreditFeature feature, LocalDate day) {
        CreditAccountEntity account = ledger.account(userId);
        LocalDate start = periodStart(account, tierService.tierOf(account, Instant.now()), feature, day);
        usageRepository.createIfMissing(userId, feature.name(), start, Instant.now());
        FeatureUsageEntity row = usageRepository.findByCreatedByAndFeatureAndPeriodStart(userId, feature, start)
                .orElseThrow();
        row.setExtra(Math.max(1, row.getExtra()));
        usageRepository.save(row);
    }

    @Transactional
    public boolean hasExtra(UUID userId, CreditFeature feature, LocalDate day) {
        CreditAccountEntity account = ledger.account(userId);
        LocalDate start = periodStart(account, tierService.tierOf(account, Instant.now()), feature, day);
        return usageRepository.findByCreatedByAndFeatureAndPeriodStart(userId, feature, start)
                .map(r -> r.getExtra() > 0).orElse(false);
    }

    private LocalDate periodStart(CreditAccountEntity account, Tier tier, CreditFeature feature, LocalDate today) {
        return CreditPeriods.start(properties.rule(tier).periodOf(feature), account.getCycleAnchor(), today);
    }
}
