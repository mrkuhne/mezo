package io.mrkuhne.mezo.feature.capacity.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.capacity.service.CapacityCalculator.Capacity;
import io.mrkuhne.mezo.feature.capacity.service.CapacityCalculator.Factor;
import io.mrkuhne.mezo.feature.capacity.service.DemandCalculator.Demand;
import java.time.ZoneId;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The reason names the pulse the factor was judged by (mezo-r36n9.526). Invented figures. */
class CapacityReasonFactsTest {

    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");
    private static final Demand QUIET = new Demand(0, 0, 0, 0, List.of(), new double[19]);

    private static String reason(String pulseLabel) {
        return CapacityReasonFacts.of(QUIET,
            new Capacity(8.0, List.of(new Factor("rhr", pulseLabel, "+6", -1, 0.92))), ZONE);
    }

    @Test
    void aHighNightPulseIsNotCalledResting() {
        assertThat(reason("Éjszakai pulzus")).isEqualTo("magas éjszakai pulzus");
    }

    @Test
    void aHighRestingPulseKeepsItsName() {
        assertThat(reason("Nyugalmi pulzus")).isEqualTo("magas nyugalmi pulzus");
    }
}
