package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.techcore.credit.CreditDenial;
import io.mrkuhne.mezo.techcore.credit.CreditRequiredException;
import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import io.mrkuhne.mezo.feature.credit.entity.CreditAccountEntity;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.CreditLedgerEntity;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.repository.CreditLedgerRepository;
import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.458 spec §4.2/§4.6: the only writer of a balance. Every change is one ledger row under the account's row
 * lock; a repeated {@code sourceKey} changes nothing; a spend never takes the balance below zero; new credits pay a
 * refund debt first.
 */
@Service
@RequiredArgsConstructor
public class CreditLedgerService {

    private final CreditAccountRepository accountRepository;
    private final CreditLedgerRepository ledgerRepository;
    private final CreditProperties properties;
    private final EntityManager entityManager;

    /** The account row, created with the default tier on first sight. */
    @Transactional
    public CreditAccountEntity account(UUID userId) {
        accountRepository.createIfMissing(userId, properties.defaultTier().name(), Instant.now());
        return accountRepository.findById(userId).orElseThrow();
    }

    /**
     * The account under its row lock, re-read after the lock is held (review finding 3): an instance this transaction
     * loaded earlier may be stale, and writing it back would undo another transaction's balance change.
     */
    @Transactional
    public CreditAccountEntity lockedAccount(UUID userId) {
        accountRepository.createIfMissing(userId, properties.defaultTier().name(), Instant.now());
        entityManager.flush();
        CreditAccountEntity account = accountRepository.lockFor(userId).orElseThrow();
        entityManager.refresh(account);
        return account;
    }

    /** Whether a change with this key was already posted for the user. */
    @Transactional(readOnly = true)
    public boolean posted(UUID userId, String sourceKey) {
        return ledgerRepository.existsByCreatedByAndSourceKey(userId, sourceKey);
    }

    @Transactional
    public int balance(UUID userId) {
        return account(userId).getBalanceTenths();
    }

    /**
     * Posts one change and returns the new balance. {@code amountTenths} is positive; {@code kind} decides the
     * direction (SPEND, WITHHOLD and REFUND take, the rest add).
     *
     * @throws CreditRequiredException NOT_ENOUGH_CREDIT when a SPEND is more than the balance
     */
    @Transactional
    public int post(UUID userId, CreditKind kind, int amountTenths, CreditFeature feature, String sourceKey) {
        amountTenths = Math.abs(amountTenths);
        CreditAccountEntity account = lockedAccount(userId);
        if (ledgerRepository.existsByCreatedByAndSourceKey(userId, sourceKey)) {
            return account.getBalanceTenths();
        }
        int balance = account.getBalanceTenths();
        int delta;
        switch (kind) {
            case SPEND -> {
                if (balance < amountTenths) {
                    throw new CreditRequiredException(new CreditDenial("NOT_ENOUGH_CREDIT",
                            feature == null ? null : feature.name(), amountTenths, balance));
                }
                delta = -amountTenths;
            }
            case WITHHOLD -> delta = -Math.min(balance, amountTenths);
            case REFUND -> {
                int taken = Math.min(balance, amountTenths);
                account.setDebtTenths(account.getDebtTenths() + amountTenths - taken);
                delta = -taken;
            }
            default -> {
                int paid = Math.min(account.getDebtTenths(), amountTenths);
                account.setDebtTenths(account.getDebtTenths() - paid);
                delta = amountTenths - paid;
            }
        }
        account.setBalanceTenths(balance + delta);
        accountRepository.save(account);
        CreditLedgerEntity row = new CreditLedgerEntity();
        row.setCreatedBy(userId);
        row.setKind(kind);
        row.setAmountTenths(delta);
        row.setFeature(feature);
        row.setSourceKey(sourceKey);
        row.setBalanceAfter(account.getBalanceTenths());
        ledgerRepository.save(row);
        return account.getBalanceTenths();
    }
}
