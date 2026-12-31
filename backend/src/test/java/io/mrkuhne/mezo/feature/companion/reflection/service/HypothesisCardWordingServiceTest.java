package io.mrkuhne.mezo.feature.companion.reflection.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** The pure half of {@link HypothesisCardWordingService} (mezo-r36n9): which title still needs rewording. */
class HypothesisCardWordingServiceTest {

    @Test
    void testReadsAsSentence_shouldBeFalse_whenTitleIsATopicLabel() {
        assertThat(HypothesisCardWordingService.readsAsSentence("Időkeret és tervezett edzésintenzitás")).isFalse();
        assertThat(HypothesisCardWordingService.readsAsSentence("  ")).isFalse();
        assertThat(HypothesisCardWordingService.readsAsSentence(null)).isFalse();
    }

    @Test
    void testReadsAsSentence_shouldBeTrue_whenTitleEndsLikeASentence() {
        assertThat(HypothesisCardWordingService.readsAsSentence("Hosszú munkanap után később fekszel le.")).isTrue();
        assertThat(HypothesisCardWordingService.readsAsSentence("A reggeli mozgás miatt keltél korábban?")).isTrue();
        assertThat(HypothesisCardWordingService.readsAsSentence("„Hosszú nap után később fekszel le.” ")).isTrue();
        assertThat(HypothesisCardWordingService.readsAsSentence("Hosszú nap után később fekszel le…")).isTrue();
    }

    @Test
    void testSentence_shouldEndLikeASentence_whenTheModelLeftThePeriodOff() {
        assertThat(HypothesisCardWordingService.sentence(" Hosszú munkanap után később fekszel le "))
                .isEqualTo("Hosszú munkanap után később fekszel le.");
        assertThat(HypothesisCardWordingService.sentence("Hosszú munkanap után később fekszel le."))
                .isEqualTo("Hosszú munkanap után később fekszel le.");
    }

    @Test
    void testSentence_shouldFitTheColumnAndStayASentence_whenTooLong() {
        String stored = HypothesisCardWordingService.sentence("szó ".repeat(80));

        assertThat(stored).hasSizeLessThanOrEqualTo(200);
        assertThat(HypothesisCardWordingService.readsAsSentence(stored)).isTrue();
        // exactly at the column's length with no period: the period must not make it 201
        assertThat(HypothesisCardWordingService.sentence("a".repeat(200))).hasSize(200).endsWith("…");
    }
}
