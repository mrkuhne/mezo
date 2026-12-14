package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import io.mrkuhne.mezo.feature.credit.entity.CreditAccountEntity;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import io.mrkuhne.mezo.techcore.credit.Period;
import java.time.Instant;
import java.time.LocalDate;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * mezo-r36n9.458 spec §4.2: each paid account gets its tier's monthly grant on its cycle day, capped by the ceiling
 * ({@code min(grant, ceiling − balance)}), once per cycle day ({@code grant:<day>}). Runs with gating off too.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class MonthlyGrantJob {

    private final CreditAccountRepository accounts;
    private final CreditLedgerService ledger;
    private final TierService tierService;
    private final CreditProperties properties;

    @Scheduled(cron = "${mezo.credit.grant-cron:0 10 4 * * *}", zone = "Europe/Budapest")
    public void run() {
        grant(CreditDays.today());
    }

    /** The deploy that turns an account paid after the night run (or a restart) does not wait a month for it. */
    @EventListener(ApplicationReadyEvent.class)
    public void catchUp() {
        grant(CreditDays.today());
    }

    /**
     * Grants each paying account its current cycle's credit once, keyed by the cycle's first day: a run missed on the
     * cycle day (the account appeared later that day, the job was down) is caught up on the next run.
     */
    public void grant(LocalDate today) {
        Instant now = Instant.now();
        for (CreditAccountEntity account : accounts.findAll()) {
            try {
                Tier tier = tierService.tierOf(account, now);
                if (tier == Tier.FREE) {
                    continue;
                }
                LocalDate cycle = CreditPeriods.start(Period.MONTH, account.getCycleAnchor(), today);
                String key = "grant:" + cycle;
                if (ledger.posted(account.getUserId(), key)) {
                    continue;
                }
                CreditProperties.TierRule rule = properties.rule(tier);
                int room = Math.max(0, rule.ceilingTenths() - ledger.balance(account.getUserId()));
                int amount = Math.min(rule.grantTenths(), room);
                ledger.post(account.getUserId(), CreditKind.GRANT, amount, null, key);
            } catch (RuntimeException e) {
                log.warn("monthly credit grant failed for {} — the job continues", account.getUserId(), e);
            }
        }
    }
}
