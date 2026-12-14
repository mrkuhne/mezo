package io.mrkuhne.mezo.feature.credit;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepLogSavedEvent;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.repository.CreditLedgerRepository;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.feature.meal.service.MealSavedEvent;
import io.mrkuhne.mezo.feature.train.service.WorkoutFinishedEvent;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.transaction.support.TransactionTemplate;

/** mezo-r36n9.458 spec §4.4: manual logs earn a little credit, once per thing, within per-kind and daily caps. */
class CreditEarnIT extends AbstractIntegrationTest {

    @Autowired private ApplicationEventPublisher events;
    @Autowired private TransactionTemplate tx;
    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditLedgerRepository rows;
    @Autowired private DatabasePopulator databasePopulator;

    private void publish(Object event) {
        tx.executeWithoutResult(s -> events.publishEvent(event));
    }

    private long earnRows(UUID user) {
        return rows.findAll().stream().filter(r -> user.equals(r.getCreatedBy()) && r.getKind() == CreditKind.EARN).count();
    }

    @Test
    void mealEarnsTwoTenths() {
        UUID u = databasePopulator.populateUser("earn-meal@test.local");
        publish(new MealSavedEvent(u, UUID.randomUUID()));
        assertThat(ledger.balance(u)).isEqualTo(2);
    }

    @Test
    void editDoesNotReEarn() {
        UUID u = databasePopulator.populateUser("earn-edit@test.local");
        UUID meal = UUID.randomUUID();
        publish(new MealSavedEvent(u, meal));
        publish(new MealSavedEvent(u, meal));
        publish(new MealSavedEvent(u, meal));
        assertThat(earnRows(u)).isEqualTo(1);
        assertThat(ledger.balance(u)).isEqualTo(2);
    }

    @Test
    void fifthMealEarnsNothing() {
        UUID u = databasePopulator.populateUser("earn-five@test.local");
        for (int i = 0; i < 5; i++) {
            publish(new MealSavedEvent(u, UUID.randomUUID()));
        }
        assertThat(earnRows(u)).isEqualTo(4);
        assertThat(ledger.balance(u)).isEqualTo(8);
    }

    @Test
    void wearableSleepDoesNotEarn() {
        UUID u = databasePopulator.populateUser("earn-sleep@test.local");
        publish(new SleepLogSavedEvent(u, LocalDate.of(2026, 12, 14), false));
        assertThat(earnRows(u)).isZero();
        publish(new SleepLogSavedEvent(u, LocalDate.of(2026, 12, 14), true));
        assertThat(ledger.balance(u)).isEqualTo(1);
    }

    @Test
    void dailyCeilingCapsAtTen() {
        UUID u = databasePopulator.populateUser("earn-ceiling@test.local");
        for (int i = 0; i < 4; i++) {
            publish(new MealSavedEvent(u, UUID.randomUUID()));
        }
        publish(new WorkoutFinishedEvent(u, UUID.randomUUID()));
        assertThat(ledger.balance(u)).isEqualTo(10);
    }

    @Test
    void earningIgnoresGatingSwitch() {
        // the default test context runs with gating off: earning still posts
        UUID u = databasePopulator.populateUser("earn-gating@test.local");
        publish(new WorkoutFinishedEvent(u, UUID.randomUUID()));
        assertThat(ledger.balance(u)).isEqualTo(3);
    }
}
