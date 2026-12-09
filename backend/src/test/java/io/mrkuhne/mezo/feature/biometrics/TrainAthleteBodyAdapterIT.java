package io.mrkuhne.mezo.feature.biometrics;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.train.service.AthleteBodyPort;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

class TrainAthleteBodyAdapterIT extends AbstractIntegrationTest {

    @Autowired private AthleteBodyPort port;
    @Autowired private WeightLogPopulator weights;
    @Autowired private DatabasePopulator databasePopulator;

    @Test
    void testWeightOnOrBefore_shouldIgnoreLaterWeighIn() {
        UUID owner = databasePopulator.populateUser("weight-before@test.local");
        LocalDate day = LocalDate.parse("2026-11-10");
        weights.createWeightLog(owner, day.minusDays(2), new BigDecimal("80.0"));
        weights.createWeightLog(owner, day.plusDays(1), new BigDecimal("82.0"));

        assertThat(port.weightOnOrBefore(owner, day)).hasValueSatisfying(w -> assertThat(w).isEqualByComparingTo("80.0"));
        assertThat(port.weightOnOrBefore(owner, day.minusDays(5))).isEmpty();
    }
}
