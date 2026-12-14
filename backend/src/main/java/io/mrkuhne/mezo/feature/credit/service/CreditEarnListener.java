package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInSavedEvent;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepLogSavedEvent;
import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.CreditLedgerEntity;
import io.mrkuhne.mezo.feature.credit.repository.CreditLedgerRepository;
import io.mrkuhne.mezo.feature.journal.repository.GratitudeEntryRepository;
import io.mrkuhne.mezo.feature.journal.repository.JournalEntryRepository;
import io.mrkuhne.mezo.feature.journal.service.GratitudeEntrySavedEvent;
import io.mrkuhne.mezo.feature.journal.service.JournalEntrySavedEvent;
import io.mrkuhne.mezo.feature.meal.service.MealSavedEvent;
import io.mrkuhne.mezo.feature.train.service.SportSessionLoggedEvent;
import io.mrkuhne.mezo.feature.train.service.WorkoutFinishedEvent;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * mezo-r36n9.458 spec §4.4: silent credits for logging. Each manual log earns a small amount once (the source key is
 * the thing logged, so an edit never re-earns), within a per-kind daily count and a daily ceiling across kinds.
 * Earning runs whatever the gating switch says. Failures never touch the save that triggered them.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class CreditEarnListener {

    static final String MEAL = "meal";
    static final String MOVE = "workout-or-sport";
    static final String SLEEP = "sleep";
    static final String CHECKIN = "checkin";
    static final String JOURNAL = "journal-or-gratitude";

    /** The source-key prefixes counted for each kind's daily cap. */
    private static final Map<String, List<String>> PREFIXES = Map.of(
            MEAL, List.of("earn:meal:"),
            MOVE, List.of("earn:workout:", "earn:sport:"),
            SLEEP, List.of("earn:sleep:"),
            CHECKIN, List.of("earn:checkin:"),
            JOURNAL, List.of("earn:journal:"));

    private final CreditLedgerService ledger;
    private final CreditLedgerRepository rows;
    private final CreditProperties properties;
    private final JournalEntryRepository journals;
    private final GratitudeEntryRepository gratitudes;

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void onMeal(MealSavedEvent e) {
        earn(e.userId(), MEAL, "earn:meal:" + e.mealId());
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void onWorkout(WorkoutFinishedEvent e) {
        earn(e.createdBy(), MOVE, "earn:workout:" + e.workoutSessionId());
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void onSport(SportSessionLoggedEvent e) {
        earn(e.userId(), MOVE, "earn:sport:" + e.date());
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void onSleep(SleepLogSavedEvent e) {
        if (e.manual()) {
            earn(e.userId(), SLEEP, "earn:sleep:" + e.date());
        }
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void onCheckIn(CheckInSavedEvent e) {
        earn(e.userId(), CHECKIN, "earn:checkin:" + e.date());
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void onJournal(JournalEntrySavedEvent e) {
        journals.findById(e.entryId()).ifPresent(j -> earn(j.getCreatedBy(), JOURNAL, "earn:journal:" + j.getOccurredOn()));
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void onGratitude(GratitudeEntrySavedEvent e) {
        gratitudes.findById(e.entryId()).ifPresent(g -> earn(g.getCreatedBy(), JOURNAL, "earn:journal:" + g.getOccurredOn()));
    }

    void earn(UUID userId, String kind, String sourceKey) {
        if (userId == null) {
            return;
        }
        try {
            CreditProperties.Earn rule = properties.earn();
            int amount = rule.tenths().getOrDefault(kind, 0);
            if (amount <= 0) {
                return;
            }
            // review minor 9: the caps are counted under the account's row lock, so two saves at once cannot both pass
            ledger.lockedAccount(userId);
            if (rows.existsByCreatedByAndSourceKey(userId, sourceKey)) {
                return;
            }
            Instant since = CreditDays.today().atStartOfDay(CreditDays.ZONE).toInstant();
            long ofKind = PREFIXES.get(kind).stream()
                    .mapToLong(p -> rows.since(userId, CreditKind.EARN, since, p).size()).sum();
            if (ofKind >= rule.maxPerDay().getOrDefault(kind, 0)) {
                return;
            }
            int today = rows.since(userId, CreditKind.EARN, since, "earn:").stream()
                    .mapToInt(CreditLedgerEntity::getAmountTenths).sum();
            int posted = Math.min(amount, rule.dailyCeilingTenths() - today);
            if (posted > 0) {
                ledger.post(userId, CreditKind.EARN, posted, null, sourceKey);
            }
        } catch (RuntimeException ex) {
            log.warn("credit earn failed for {} ({}): {}", sourceKey, kind, ex.toString());
        }
    }
}
