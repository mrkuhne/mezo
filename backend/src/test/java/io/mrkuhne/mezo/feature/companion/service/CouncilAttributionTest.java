package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** mezo-r36n9.321: the attribution reply → claim numbers. */
class CouncilAttributionTest {

    @Test
    void testParse_shouldKeepValidUniqueNumbersInOrder_atMostThree() {
        assertThat(CouncilAttribution.parse("3, 1, 3, 9, 2, 4", 5)).containsExactly(3, 1, 2);
        assertThat(CouncilAttribution.parse("1, 1, 99", 2)).containsExactly(1);
    }

    @Test
    void testParse_shouldGiveNothing_whenNoneOrGarbage() {
        assertThat(CouncilAttribution.parse("nincs", 4)).isEmpty();
        assertThat(CouncilAttribution.parse(null, 4)).isEmpty();
        assertThat(CouncilAttribution.parse("0, 99999999999999", 4)).isEmpty();
    }
}
