package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 1.2 (mezo-r36n9.485.2): the same deterministic suite with {@code current-rule} and
 * {@code supersede-on-correction} on, held to its own baseline row — the phase-1 review's evidence for switching them
 * on in production.
 */
@Import(AtlasMemoryScenarioEvalIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true"
})
class AtlasMemoryScenarioCurrentRuleEvalIT extends AtlasMemoryScenarioEvalIT {

    @Override
    protected String switchSet() {
        return "current-rule+supersede";
    }

    @Override
    protected AtlasMemoryProperties expectedSwitches() {
        return new AtlasMemoryProperties(true, true, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, 0.88, 0.93, 0.80, 0.65, false, AtlasMemoryProperties.UserModelBudget.DEFAULTS, AtlasMemoryProperties.SynthesisBudget.DEFAULTS,
                AtlasMemoryProperties.HistoryBudget.DEFAULTS, AtlasMemoryProperties.ContextLimits.DEFAULTS);
    }
}
