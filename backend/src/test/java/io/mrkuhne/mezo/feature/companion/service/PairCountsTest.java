package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import java.util.HashMap;
import java.util.Map;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.573: the counts the model used to get wrong by hand. */
class PairCountsTest {

    private static final LocalDate FROM = LocalDate.of(2026, 3, 1);

    @Test
    void testRender_shouldCountTheNextNightAndNameExceptions_whenBothGroupsHaveDays() {
        Map<LocalDate, Double> meal = new HashMap<>();
        Map<LocalDate, Double> sleep = new HashMap<>();
        for (int i = 0; i < 6; i++) {
            meal.put(FROM.plusDays(i), i < 3 ? 22.25 : 19.0);
            sleep.put(FROM.plusDays(i + 1), i < 2 ? 5.0 : 7.5); // day 3 is late but slept long
        }

        String block = PairCounts.render(meal, sleep, Map.of(), Map.of(), FROM, FROM.plusDays(6));

        assertThat(block).startsWith("SZÁMOLT EGYÜTTÁLLÁSOK")
                .contains("3 ilyen napból 2 után volt a következő éjszaka 6,5 óránál rövidebb")
                .contains("korábbi utolsó étkezés után 3 napból 0")
                .contains("késői étkezés, mégsem rövid éjszaka: 03.03")
                .contains("korai étkezés, mégis rövid éjszaka: nincs");
    }

    @Test
    void testRender_shouldCompareSameDayEnergy_whenShortAndLongNightsExist() {
        Map<LocalDate, Double> sleep = new HashMap<>();
        Map<LocalDate, Double> energy = new HashMap<>();
        for (int i = 0; i < 6; i++) {
            sleep.put(FROM.plusDays(i), i < 3 ? 5.0 : 7.5);
            energy.put(FROM.plusDays(i), i < 3 ? 4.0 : 6.0);
        }

        String block = PairCounts.render(Map.of(), sleep, energy, Map.of(), FROM, FROM.plusDays(6));

        assertThat(block).contains("rövidebb előző éjszaka után (3 nap) az energia átlaga 4,0, hosszabb után (3 nap) 6,0");
    }

    @Test
    void testRender_shouldBeEmpty_whenAGroupIsTooSmall() {
        assertThat(PairCounts.render(Map.of(FROM, 22.0), Map.of(FROM.plusDays(1), 5.0), Map.of(), Map.of(),
                FROM, FROM.plusDays(6))).isEmpty();
    }

    @Test
    void testClock_shouldPrintHourAndMinute_whenTheValueIsAClockHour() {
        assertThat(HypothesisPipelineService.clock(22.25)).isEqualTo("22:15");
        assertThat(HypothesisPipelineService.clock(24.5)).isEqualTo("00:30");
    }
}
