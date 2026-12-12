package io.mrkuhne.mezo.feature.atlas.review;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.review.config.ReviewProperties;
import io.mrkuhne.mezo.feature.atlas.review.service.NarrationGuard;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The guard that decides, scene by scene, whether a model's wording may replace the computed narrative. */
class AtlasReviewNarrationGuardTest {

    private static final ReviewProperties.Guard GUARD = new ReviewProperties.Guard(600,
        List.of("miatt", "ezért", "because", "caused", "due to"),
        List.of("legjobb", "hihetetlen", "incredible", "disaster"),
        List.of("diagnózis", "depress", "anxiety"),
        List.of("rekord", "mérföldkő", "record", "milestone"));
    private final NarrationGuard guard = new NarrationGuard(GUARD);

    private static final List<String> FACTS = List.of(
        "Alvás: 7,4 óra, mért napok: 7, előző időszak: 6,2 óra, változás: +19,4 %",
        "Hangulat: 3,8 pont, mért napok: 5");

    @Test
    void testViolations_shouldAcceptAWordingThatUsesOnlyTheFacts() {
        assertThat(guard.violations("Az alvás átlaga 7,4 óra volt, 7 napon mérve; az előző időszakban 6,2 óra.", FACTS)).isEmpty();
    }

    @Test
    void testViolations_shouldRejectAnInventedNumber() {
        assertThat(guard.violations("Az alvás átlaga 8,1 óra volt.", FACTS)).contains("number_not_in_facts");
    }

    @Test
    void testViolations_shouldRejectAnInventedMilestone() {
        assertThat(guard.violations("Új rekord született a héten.", FACTS)).contains("claim_not_in_facts");
        assertThat(guard.violations("A new milestone was reached with 7 days.", FACTS)).contains("claim_not_in_facts");
    }

    @Test
    void testViolations_shouldAcceptAMilestoneTheFactsMention() {
        List<String> facts = List.of("Új rekord: fekvenyomás, 82,5 kg");

        assertThat(guard.violations("Új rekord: fekvenyomás 82,5 kg.", facts)).isEmpty();
    }

    @Test
    void testViolations_shouldRejectCausalLanguageInBothLanguages() {
        assertThat(guard.violations("Az alvás 7,4 óra volt a kevesebb edzés miatt.", FACTS)).contains("causal_language");
        assertThat(guard.violations("Sleep was 7,4 hours because you trained less.", FACTS)).contains("causal_language");
    }

    @Test
    void testViolations_shouldRejectDramatizationAndMedicalTerms() {
        assertThat(guard.violations("Hihetetlen hét volt, az alvás 7,4 óra.", FACTS)).contains("dramatization");
        assertThat(guard.violations("Az alvás 7,4 óra, depresszió jele lehet.", FACTS)).contains("medical_term");
    }

    @Test
    void testViolations_shouldRejectAnEmptyAnswer() {
        assertThat(guard.violations("   ", FACTS)).contains("empty");
        assertThat(guard.violations(null, FACTS)).contains("empty");
    }
}
