package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 1.3 (mezo-r36n9.485.3): the deterministic suite with every phase-1 switch built so far on — {@code current-rule},
 * {@code supersede-on-correction} and {@code forget-v2} — held to its own baseline row: the phase-1 review's evidence for
 * switching them on together.
 */
@Import(AtlasMemoryScenarioEvalIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.forget-v2=true"
})
class AtlasMemoryScenarioForgetEvalIT extends AtlasMemoryScenarioEvalIT {

    @Override
    protected String switchSet() {
        return "current-rule+supersede+forget-v2";
    }

    @Override
    protected AtlasMemoryProperties expectedSwitches() {
        return new AtlasMemoryProperties(true, true, true, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, 0.88, 0.93, 0.80, 0.65, false, AtlasMemoryProperties.UserModelBudget.DEFAULTS, AtlasMemoryProperties.SynthesisBudget.DEFAULTS,
                AtlasMemoryProperties.HistoryBudget.DEFAULTS, AtlasMemoryProperties.ContextLimits.DEFAULTS);
    }
}
