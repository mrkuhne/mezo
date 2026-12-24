package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 4.5 (mezo-r36n9.485.22): the row {@code real-vectors-tuned} — the recorded production vectors with the
 * thresholds chosen on them ({@link AtlasThresholdsTest}). Production keeps the old ones until the phase review.
 */
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.trust-fence=true",
    "mezo.companion.atlas.user-only-evidence=true",
    "mezo.companion.atlas.tool-parity=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.decision-engine=true",
    "mezo.companion.atlas.durable-jobs=true",
    "mezo.companion.atlas.auto-learn=true",
    "mezo.companion.atlas.explicit-remember=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.background-synthesis=true",
    "mezo.companion.atlas.change-history=true",
    "mezo.companion.atlas.context-budget=true",
    "mezo.companion.atlas.query-intent=true",
    "mezo.companion.atlas.sensitivity-gate=true",
    "mezo.companion.atlas.fast-recall=true",
    "mezo.companion.atlas.forget-veto-similarity=0.86",
    "mezo.companion.atlas.veto-near-similarity=0.55",
    "mezo.companion.atlas.veto-conflict-guard=true",
    "mezo.companion.atlas.decision-ambiguous-similarity=0.55"
})
class AtlasMemoryScenarioRealVectorsTunedEvalIT extends AtlasMemoryScenarioRealVectorsEvalIT {

    @Override
    protected String switchSet() {
        return "real-vectors-tuned";
    }

    @Override
    protected AtlasMemoryProperties expectedSwitches() {
        return switches(AtlasThresholdsTest.VETO, AtlasThresholdsTest.AMBIGUOUS, AtlasThresholdsTest.NEAR, true);
    }
}
