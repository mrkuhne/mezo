package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 1.4 (mezo-r36n9.485.4): the phase-1 review's evidence — the deterministic suite with every phase-1 switch on
 * (1.2 {@code current-rule} + {@code supersede-on-correction}, 1.3 {@code forget-v2}, 1.4 {@code trust-fence} +
 * {@code user-only-evidence} + {@code tool-parity}), held to its own baseline row {@code phase-1}.
 */
@Import(AtlasMemoryScenarioEvalIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.trust-fence=true",
    "mezo.companion.atlas.user-only-evidence=true",
    "mezo.companion.atlas.tool-parity=true"
})
class AtlasMemoryScenarioPhaseOneEvalIT extends AtlasMemoryScenarioEvalIT {

    @Override
    protected String switchSet() {
        return "phase-1";
    }

    @Override
    protected AtlasMemoryProperties expectedSwitches() {
        return new AtlasMemoryProperties(true, true, true, true, true, true, false, false, false, false, false, false, false, false, false, false, false, false, 0.88, 0.93, 0.80, 0.65, false, AtlasMemoryProperties.UserModelBudget.DEFAULTS, AtlasMemoryProperties.SynthesisBudget.DEFAULTS,
                AtlasMemoryProperties.HistoryBudget.DEFAULTS, AtlasMemoryProperties.ContextLimits.DEFAULTS);
    }
}
