package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.MemoryDecisionEngine.Decision;
import io.mrkuhne.mezo.feature.companion.service.MemoryDecisionEngine.Input;
import io.mrkuhne.mezo.feature.companion.service.MemoryDecisionEngine.Neighbour;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Atlas 2.2 (mezo-r36n9.485.6): the pure decision table — every action, and what outranks what. */
class MemoryDecisionEngineTest {

    private static final double SAME = 0.93;
    private static final double AMBIGUOUS = 0.80;
    private static final UUID LIVE = UUID.randomUUID();
    private static final UUID OTHER_LIVE = UUID.randomUUID();
    private static final UUID PENDING = UUID.randomUUID();

    private static Neighbour live(UUID id, String category, double cosine, double lexical) {
        return new Neighbour(Neighbour.Kind.LIVE, id, category, cosine, lexical, false);
    }

    private static Neighbour pending(double cosine, double lexical) {
        return new Neighbour(Neighbour.Kind.PENDING, PENDING, "train", cosine, lexical, false);
    }

    private static Input input(List<Neighbour> neighbours) {
        return new Input("train", null, null, null, null, neighbours, Map.of(), false);
    }

    private static Decision decide(Input input) {
        return MemoryDecisionEngine.decide(input, SAME, AMBIGUOUS);
    }

    @Test
    void testDecide_shouldCreate_whenNoNeighbour() {
        Decision d = decide(input(List.of()));
        assertThat(d.action()).isEqualTo(MemoryAction.CREATE);
        assertThat(d.reason()).isEqualTo("new");
    }

    @Test
    void testDecide_shouldIgnore_whenTombstonedEvenWithAnExactLiveTwin() {
        Decision d = decide(new Input("train", "exact", LIVE, null, null, List.of(), Map.of(), false));
        assertThat(d.action()).isEqualTo(MemoryAction.IGNORE);
        assertThat(d.reason()).isEqualTo("tombstone:exact");
    }

    @Test
    void testDecide_shouldReinforce_whenExactLive() {
        Decision d = decide(new Input("train", null, LIVE, PENDING, null, List.of(), Map.of(), false));
        assertThat(d.action()).isEqualTo(MemoryAction.REINFORCE);
        assertThat(d.targetFactId()).isEqualTo(LIVE);
    }

    @Test
    void testDecide_shouldMerge_whenExactPending() {
        Decision d = decide(new Input("train", null, null, PENDING, null, List.of(), Map.of(), false));
        assertThat(d.action()).isEqualTo(MemoryAction.MERGE);
        assertThat(d.targetCandidateId()).isEqualTo(PENDING);
    }

    @Test
    void testDecide_shouldReinforceWithoutAsking_whenVectorAtTheSameThresholdAndSameCategory() {
        Decision d = decide(input(List.of(live(LIVE, "train", 0.95, 0.1))));
        assertThat(d.action()).isEqualTo(MemoryAction.REINFORCE);
        assertThat(d.reason()).isEqualTo("vector:0.95");
    }

    @Test
    void testDecide_shouldAskInsteadOfReinforcing_whenAStrongVectorCarriesAConflictCue() {
        // "3x a week" vs "5x a week", "eat meat" vs "no longer eat meat": embeddings call them near-identical
        Neighbour cued = new Neighbour(Neighbour.Kind.LIVE, LIVE, "train", 0.97, 0.9, true);
        Decision unlabelled = decide(input(List.of(cued)));
        Decision labelled = decide(new Input("train", null, null, null, null, List.of(cued),
                Map.of(LIVE, FactRelation.TEMPORAL_CHANGE), false));
        assertThat(unlabelled.action()).isEqualTo(MemoryAction.CREATE);
        assertThat(labelled.action()).isEqualTo(MemoryAction.SUPERSEDE);
        assertThat(MemoryDecisionEngine.ambiguous(cued, SAME, AMBIGUOUS)).isTrue();
    }

    @Test
    void testDecide_shouldPreferTheExtractorsReplacement_overAStrongVector() {
        Decision d = decide(new Input("train", null, null, null, LIVE, List.of(live(LIVE, "train", 0.97, 0.9)),
                Map.of(), false));
        assertThat(d.action()).isEqualTo(MemoryAction.SUPERSEDE);
    }

    @Test
    void testDecide_shouldNotReinforce_whenStrongVectorButOtherCategory() {
        // a near-identical sentence filed under another category is not the same fact without the model saying so
        Decision d = decide(input(List.of(live(LIVE, "life", 0.95, 0.0))));
        assertThat(d.action()).isEqualTo(MemoryAction.CREATE);
    }

    @Test
    void testDecide_shouldMerge_whenStrongVectorToPending() {
        Decision d = decide(input(List.of(pending(0.96, 0.0))));
        assertThat(d.action()).isEqualTo(MemoryAction.MERGE);
        assertThat(d.targetCandidateId()).isEqualTo(PENDING);
    }

    @Test
    void testDecide_shouldMapEveryLabelOfAnAmbiguousLiveNeighbour() {
        Map<FactRelation, MemoryAction> expected = Map.of(
                FactRelation.SAME, MemoryAction.REINFORCE,
                FactRelation.REFINEMENT, MemoryAction.REFINE,
                FactRelation.TEMPORAL_CHANGE, MemoryAction.SUPERSEDE,
                FactRelation.CORRECTION, MemoryAction.CORRECT,
                FactRelation.ENDS, MemoryAction.ARCHIVE,
                FactRelation.COEXISTS, MemoryAction.CREATE,
                FactRelation.AMBIGUOUS, MemoryAction.REQUEST_CONFIRMATION);
        expected.forEach((label, action) -> {
            Decision d = decide(new Input("train", null, null, null, null, List.of(live(LIVE, "train", 0.88, 0)),
                    Map.of(LIVE, label), false));
            assertThat(d.action()).as(label.name()).isEqualTo(action);
            if (action == MemoryAction.SUPERSEDE) {
                assertThat(d.targetFactId()).isEqualTo(LIVE);
            }
        });
    }

    @Test
    void testDecide_shouldAskForConfirmation_whenAnyLabelCrossesCategories() {
        for (FactRelation label : List.of(FactRelation.SAME, FactRelation.REFINEMENT, FactRelation.CORRECTION,
                FactRelation.ENDS, FactRelation.TEMPORAL_CHANGE, FactRelation.AMBIGUOUS)) {
            Decision d = decide(new Input("train", null, null, null, null, List.of(live(LIVE, "life", 0.85, 0)),
                    Map.of(LIVE, label), false));
            assertThat(d.action()).as(label.name()).isEqualTo(MemoryAction.REQUEST_CONFIRMATION);
            assertThat(d.targetFactId()).as(label.name()).isNull();
        }
    }

    @Test
    void testDecide_shouldTreatLexicalOverlapAsAmbiguous_whenNoVector() {
        Decision d = decide(new Input("train", null, null, null, null, List.of(live(LIVE, "train", Double.NaN, 0.6)),
                Map.of(LIVE, FactRelation.REFINEMENT), false));
        assertThat(d.action()).isEqualTo(MemoryAction.REFINE);
        assertThat(d.targetFactId()).isEqualTo(LIVE);
        assertThat(d.reason()).isEqualTo("lexical:0.60+label:REFINEMENT");
    }

    @Test
    void testDecide_shouldMergeIntoPending_onlyWhenLabelledSame() {
        Decision same = decide(new Input("train", null, null, null, null, List.of(pending(0.85, 0)),
                Map.of(PENDING, FactRelation.SAME), false));
        Decision change = decide(new Input("train", null, null, null, null, List.of(pending(0.85, 0)),
                Map.of(PENDING, FactRelation.TEMPORAL_CHANGE), false));
        assertThat(same.action()).isEqualTo(MemoryAction.MERGE);
        assertThat(change.action()).isEqualTo(MemoryAction.CREATE);
    }

    @Test
    void testDecide_shouldAskForConfirmation_whenTheRelationCallFailedForAnAmbiguousNeighbour() {
        Decision d = decide(new Input("train", null, null, null, null, List.of(live(LIVE, "train", 0.85, 0)),
                Map.of(), true));
        assertThat(d.action()).isEqualTo(MemoryAction.REQUEST_CONFIRMATION);
        assertThat(d.reason()).isEqualTo("relation:failed");
    }

    @Test
    void testDecide_shouldCreate_whenTheRelationCallFailedButNoNeighbourWasAmbiguous() {
        Decision d = decide(new Input("train", null, null, null, null, List.of(live(LIVE, "train", 0.2, 0.1)),
                Map.of(), true));
        assertThat(d.action()).isEqualTo(MemoryAction.CREATE);
    }

    @Test
    void testDecide_shouldSupersedeTheExtractorsReplacement_whenUnlabelled() {
        Decision d = decide(new Input("train", null, null, null, LIVE, List.of(), Map.of(), false));
        assertThat(d.action()).isEqualTo(MemoryAction.SUPERSEDE);
        assertThat(d.targetFactId()).isEqualTo(LIVE);
        assertThat(d.reason()).isEqualTo("extractor:replaces");
    }

    @Test
    void testDecide_shouldLetTheLabelRefineTheExtractorsReplacement() {
        Map<FactRelation, MemoryAction> expected = Map.of(
                FactRelation.CORRECTION, MemoryAction.CORRECT,
                FactRelation.REFINEMENT, MemoryAction.REFINE,
                FactRelation.ENDS, MemoryAction.ARCHIVE,
                FactRelation.SAME, MemoryAction.REQUEST_CONFIRMATION, // B5: "the same" of a replacement is the owner's call
                FactRelation.TEMPORAL_CHANGE, MemoryAction.SUPERSEDE,
                FactRelation.COEXISTS, MemoryAction.SUPERSEDE,
                FactRelation.AMBIGUOUS, MemoryAction.SUPERSEDE);
        expected.forEach((label, action) -> {
            Decision d = decide(new Input("train", null, null, null, LIVE, List.of(), Map.of(LIVE, label), false));
            assertThat(d.action()).as(label.name()).isEqualTo(action);
            assertThat(d.targetFactId()).isEqualTo(LIVE);
        });
    }

    @Test
    void testDecide_shouldTakeTheBestScoredLabelledNeighbour_skippingCoexists() {
        Map<UUID, FactRelation> labels = new HashMap<>();
        labels.put(OTHER_LIVE, FactRelation.COEXISTS);
        labels.put(LIVE, FactRelation.CORRECTION);
        Decision d = decide(new Input("train", null, null, null, null,
                List.of(live(OTHER_LIVE, "train", 0.90, 0), live(LIVE, "train", 0.82, 0)), labels, false));
        assertThat(d.action()).isEqualTo(MemoryAction.CORRECT);
        assertThat(d.targetFactId()).isEqualTo(LIVE);
    }

    @Test
    void testAmbiguous_shouldBeTheBandBetweenTheThresholds() {
        assertThat(MemoryDecisionEngine.ambiguous(live(LIVE, "train", 0.80, 0), SAME, AMBIGUOUS)).isTrue();
        assertThat(MemoryDecisionEngine.ambiguous(live(LIVE, "train", 0.79, 0.2), SAME, AMBIGUOUS)).isFalse();
        assertThat(MemoryDecisionEngine.ambiguous(live(LIVE, "train", 0.79, 0.5), SAME, AMBIGUOUS)).isTrue();
        assertThat(MemoryDecisionEngine.ambiguous(live(LIVE, "train", 0.93, 0.9), SAME, AMBIGUOUS)).isFalse();
    }

    private static Neighbour cued(Neighbour.Kind kind, UUID id, double cosine) {
        return new Neighbour(kind, id, "train", cosine, 0.2, true);
    }

    @Test
    void testDecide_shouldAskInsteadOfReinforcing_whenTheJudgeSaysSameOnACuedLivePair() {
        Decision d = decide(new Input("train", null, null, null, null, List.of(cued(Neighbour.Kind.LIVE, LIVE, 0.88)),
                Map.of(LIVE, FactRelation.SAME), false));
        assertThat(d.action()).isEqualTo(MemoryAction.REQUEST_CONFIRMATION);
        assertThat(d.targetFactId()).isEqualTo(LIVE); // kept so the proposal can show the related fact
    }

    @Test
    void testDecide_shouldAskInsteadOfMerging_whenTheJudgeSaysSameOnACuedPendingPair() {
        Decision d = decide(new Input("train", null, null, null, null,
                List.of(cued(Neighbour.Kind.PENDING, PENDING, 0.88)), Map.of(PENDING, FactRelation.SAME), false));
        assertThat(d.action()).isEqualTo(MemoryAction.REQUEST_CONFIRMATION);
        assertThat(d.targetCandidateId()).isNull();
    }

    @Test
    void testDecide_shouldAskInsteadOfReinforcing_whenTheJudgeSaysSameOnTheExtractorsReplacement() {
        Decision d = decide(new Input("train", null, null, null, LIVE, List.of(), Map.of(LIVE, FactRelation.SAME), false));
        assertThat(d.action()).isEqualTo(MemoryAction.REQUEST_CONFIRMATION);
        assertThat(d.targetFactId()).isEqualTo(LIVE);
    }

    @Test
    void testDecide_shouldKeepReinforceAndMerge_whenSameWithoutACueOrReplacement() {
        Decision live = decide(new Input("train", null, null, null, null, List.of(live(LIVE, "train", 0.88, 0)),
                Map.of(LIVE, FactRelation.SAME), false));
        Decision pending = decide(new Input("train", null, null, null, null, List.of(pending(0.88, 0)),
                Map.of(PENDING, FactRelation.SAME), false));
        assertThat(live.action()).isEqualTo(MemoryAction.REINFORCE);
        assertThat(pending.action()).isEqualTo(MemoryAction.MERGE);
    }

    @Test
    void testDecide_shouldNeverLetABlockedNeighbourDriveAnAction() {
        UUID blocked = UUID.randomUUID();
        Neighbour strong = new Neighbour(Neighbour.Kind.BLOCKED, blocked, "train", 0.99, 1.0, false);
        Decision d = decide(new Input("train", null, null, null, null, List.of(strong),
                Map.of(blocked, FactRelation.SAME), false));
        assertThat(d.action()).isEqualTo(MemoryAction.CREATE);
        assertThat(d.reason()).isEqualTo("new");
        assertThat(MemoryDecisionEngine.ambiguous(strong, SAME, AMBIGUOUS)).isFalse();
    }
}
