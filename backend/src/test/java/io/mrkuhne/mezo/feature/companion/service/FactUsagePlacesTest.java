package io.mrkuhne.mezo.feature.companion.service;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class FactUsagePlacesTest {

    @Test
    void mapsEveryOwnerFacingPlace() {
        assertThat(FactUsagePlaces.of("MORNING_BRIEFING")).isEqualTo("morning");
        assertThat(FactUsagePlaces.of("CHAT_AMBIENT")).isEqualTo("chat");
        assertThat(FactUsagePlaces.of("WEEKLY_MEMOIR")).isEqualTo("weekly");
        assertThat(FactUsagePlaces.of("EXTRACTION")).isEqualTo("learning");
    }

    @Test
    void everythingElseIsBackground() {
        for (String policy : new String[] {"PREDICTION_EVIDENCE", "REFLECTION", "SIMILAR_DAYS", "CHARACTER_EVIDENCE",
                "PERSONAL_CONTEXT", "SOMETHING_NEW", null}) {
            assertThat(FactUsagePlaces.of(policy)).isEqualTo("background");
        }
    }

    @Test
    void daySummaryIsAnExtractionRunWithTheDaySummaryQuery() {
        assertThat(FactUsagePlaces.of("EXTRACTION", "NAPI ÖSSZEFOGLALÓ: ma sokat aludtam")).isEqualTo("daySummary");
        assertThat(FactUsagePlaces.of("EXTRACTION", "valami más")).isEqualTo("learning");
        assertThat(FactUsagePlaces.of("CHAT_AMBIENT", "NAPI ÖSSZEFOGLALÓ")).isEqualTo("chat");
    }
}
