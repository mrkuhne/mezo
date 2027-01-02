package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.boop.service.NightFacts.Night;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.634: what the kept words of a night hang on. */
class BoopNightKeyTest {

    private static final Night NIGHT = night(370);
    private static final LocalTime BED = LocalTime.of(22, 30);

    @Test
    void testNightPart_shouldStand_whenOnlyTheEveningChanged() {
        assertThat(BoopNightService.nightPart(NIGHT, BED)).isEqualTo(BoopNightService.nightPart(night(370), BED));
        assertThat(BoopNightService.key(NIGHT, BED, null)).hasSize(64);
    }

    @Test
    void testNightPart_shouldChange_whenTheNightWasCorrectedOrTheBedtimeMoved() {
        assertThat(BoopNightService.nightPart(night(395), BED)).isNotEqualTo(BoopNightService.nightPart(NIGHT, BED));
        // the words name tonight's bedtime: a moved one would leave an old time on the page
        assertThat(BoopNightService.nightPart(NIGHT, BED.plusMinutes(30))).isNotEqualTo(BoopNightService.nightPart(NIGHT, BED));
    }

    private static Night night(int totalMin) {
        return new Night(LocalDate.of(2026, 11, 10), "00:35", "06:50", totalMin, 390, 85, 65, 200, 25, 52, "Oura", List.of());
    }
}
