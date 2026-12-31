package io.mrkuhne.mezo.feature.companion.reflection.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** The pure half of {@link PatternWordingService} (mezo-r36n9): which title still needs rewording. */
class PatternWordingTest {

    @Test
    void testReadsAsSentence_shouldBeFalse_whenTitleIsATopicLabel() {
        assertThat(PatternWordingService.readsAsSentence("Időkeret és tervezett edzésintenzitás")).isFalse();
        assertThat(PatternWordingService.readsAsSentence("  ")).isFalse();
        assertThat(PatternWordingService.readsAsSentence(null)).isFalse();
    }

    @Test
    void testReadsAsSentence_shouldBeTrue_whenTitleEndsLikeASentence() {
        assertThat(PatternWordingService.readsAsSentence("Hosszú munkanap után később fekszel le.")).isTrue();
        assertThat(PatternWordingService.readsAsSentence("A reggeli mozgás miatt keltél korábban?")).isTrue();
        assertThat(PatternWordingService.readsAsSentence("„Hosszú nap után később fekszel le.” ")).isTrue();
        assertThat(PatternWordingService.readsAsSentence("Hosszú nap után később fekszel le…")).isTrue();
    }

    @Test
    void testSentence_shouldEndLikeASentence_whenTheModelLeftThePeriodOff() {
        assertThat(PatternWordingService.sentence(" Hosszú munkanap után később fekszel le "))
                .isEqualTo("Hosszú munkanap után később fekszel le.");
        assertThat(PatternWordingService.sentence("Hosszú munkanap után később fekszel le."))
                .isEqualTo("Hosszú munkanap után később fekszel le.");
    }

    @Test
    void testSentence_shouldFitTheColumnAndStayASentence_whenTooLong() {
        String stored = PatternWordingService.sentence("szó ".repeat(80));

        assertThat(stored).hasSizeLessThanOrEqualTo(200);
        assertThat(PatternWordingService.readsAsSentence(stored)).isTrue();
    }
}
