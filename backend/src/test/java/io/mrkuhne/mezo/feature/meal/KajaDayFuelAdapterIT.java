package io.mrkuhne.mezo.feature.meal;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.KajaDay;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayService;
import io.mrkuhne.mezo.feature.train.service.DayFuelPort;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

class KajaDayFuelAdapterIT extends AbstractIntegrationTest {

    @Autowired private DayFuelPort port;
    @Autowired private KajaDayService kajaDayService;
    @Autowired private DatabasePopulator databasePopulator;

    @Test
    void testFuel_shouldEqualKajaDay_whenMealsAndWorkoutExist() {
        UUID owner = databasePopulator.populateUser("fuel-port@test.local");
        LocalDate day = LocalDate.parse("2026-11-10");
        KajaDay kaja = kajaDayService.day(owner, day, false);

        DayFuelPort.DayFuel fuel = port.fuel(owner, day).orElseThrow();

        assertThat(fuel.eatenKcal()).isEqualTo(kaja.getEnergy().getEatenKcal());
        assertThat(fuel.burnedKcal()).isEqualTo(kaja.getEnergy().getActiveKcal());
        assertThat(fuel.proteinG()).isEqualTo(kaja.getMacros().getP());
        assertThat(fuel.proteinTargetG()).isEqualTo(kaja.getMacros().getTargetP());
    }
}
