package io.mrkuhne.mezo.feature.wearable;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.wearable.service.BurnedEnergy;
import java.util.Arrays;
import org.junit.jupiter.api.Test;

class BurnedEnergyTest {

    @Test
    void dayTotalAloneIsKept() {
        assertThat(BurnedEnergy.of(420, Arrays.asList())).isEqualTo(420);
    }

    @Test
    void workoutsFillADayWithoutATotal() {
        // A watch app that writes only the workout's energy (e.g. Huawei Health) still gives the day a burn.
        assertThat(BurnedEnergy.of(null, Arrays.asList(360, null, 40))).isEqualTo(400);
    }

    @Test
    void theLargerWinsWhenBothExist() {
        assertThat(BurnedEnergy.of(300, Arrays.asList(360))).isEqualTo(360);
        assertThat(BurnedEnergy.of(800, Arrays.asList(360))).isEqualTo(800);
    }

    @Test
    void nothingKnownStaysUnknown() {
        assertThat(BurnedEnergy.of(null, Arrays.asList())).isNull();
        assertThat(BurnedEnergy.of(null, Arrays.asList((Integer) null))).isNull();
    }
}
