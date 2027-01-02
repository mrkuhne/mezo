package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.proactive.entity.DiagnosisEntity;
import io.mrkuhne.mezo.feature.proactive.service.DiagnosisService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * The cause finder reads the common source and waits for the model before anything is saved: a source that fails would
 * otherwise undo the report too, and a database connection would be held for the whole wait.
 */
class DiagnosisAsksBeforeItSavesIT extends ApiIntegrationTest {

    private final List<Boolean> saving = new ArrayList<>();

    @MockitoBean private CompanionLlm model;
    @Autowired private DiagnosisService diagnoses;
    @Autowired private SleepLogPopulator sleeps;
    @Autowired private CheckInPopulator checkIns;

    @Test
    void theModelIsAskedOutsideTheSave() {
        when(model.completeSmart(any(), any())).thenAnswer(call -> {
            saving.add(TransactionSynchronizationManager.isActualTransactionActive());
            return "{\"verdict\":\"Kevés volt az alvás.\",\"confidence\":\"weak\",\"suspects\":[{\"title\":\"Alvás\","
                + "\"claim\":\"Kevesebbet aludtál.\",\"evidenceIndexes\":[0],\"strength\":\"weak\",\"probe\":{"
                + "\"text\":\"Feküdj le korábban.\",\"metricKey\":\"SLEEP_DURATION_H\",\"expectedDirection\":\"up\","
                + "\"totalDays\":7}}]}";
        });
        UUID owner = registerUser("diagnosis").id();
        LocalDate today = LocalDate.now();
        for (int i = 1; i <= 42; i++) {
            sleeps.createSleepLog(owner, today.minusDays(i), new BigDecimal(i < 14 ? "5.8" : "7.4"), i < 14 ? 4 : 8);
            checkIns.createCheckIn(owner, today.minusDays(i), "20:00", i < 14 ? 4 : 7, i < 14 ? 8 : 4, null);
        }

        assertThat(diagnoses.generate(owner, DiagnosisEntity.PHENOMENON_FATIGUE, null).getVerdict())
            .isEqualTo("Kevés volt az alvás.");
        assertThat(saving).containsExactly(false);
    }
}
