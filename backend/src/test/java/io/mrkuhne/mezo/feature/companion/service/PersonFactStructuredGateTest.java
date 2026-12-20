package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.PersonFactExtractionService.ExtractedPersonFact;
import org.junit.jupiter.api.Test;

/** Atlas 2.1 (mezo-r36n9.485.5): person facts under structured extraction. Invented examples only. */
class PersonFactStructuredGateTest {

    private static ExtractedPersonFact f(String modality, String quote, String confidence) {
        return new ExtractedPersonFact("Bence", "preference", "Bence szereti a jazzt.", confidence, modality, quote, null, null);
    }

    @Test
    void testAsserted_shouldKeepOnlyTheUsersOwnAssertion() {
        assertThat(PersonFactExtractionService.asserted(f("asserted", "q", "high"))).isTrue();
        assertThat(PersonFactExtractionService.asserted(f(null, "q", "high"))).isTrue();
        assertThat(PersonFactExtractionService.asserted(f("hypothetical", "q", "high"))).isFalse();
        assertThat(PersonFactExtractionService.asserted(f("quoted", "q", "high"))).isFalse();
    }

    @Test
    void testCapped_shouldLowerAnUnverifiedHighConfidence() {
        String said = "Bence imádja a jazzt.";
        assertThat(PersonFactExtractionService.capped(f("asserted", "Bence imádja a jazzt", "high"), said)
                .confidence()).isEqualTo("high");
        assertThat(PersonFactExtractionService.capped(f("asserted", "Bence zenész", "high"), said).confidence())
                .isEqualTo("medium");
        assertThat(PersonFactExtractionService.capped(f("asserted", null, "low"), said).confidence()).isEqualTo("low");
    }
}
