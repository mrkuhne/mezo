package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 5.2b (mezo-r36n9.485.39): the row {@code single-store} — {@code phase-4} plus the switch that stops writing
 * the legacy table. The switch changes where a memory is written, never what is stored or found, so every metric of
 * this row must equal {@code phase-4}: its baseline row is a copy of that one, and the run itself is compared with
 * the {@code phase-4} row for equality ({@link #mustEqualRow}).
 */
@Import(AtlasMemoryScenarioEvalIT.Configuration.class)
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
    "mezo.companion.atlas.single-store=true"
})
class AtlasMemoryScenarioSingleStoreEvalIT extends AtlasMemoryScenarioEvalIT {

    @Override
    protected String switchSet() {
        return "single-store";
    }

    @Override
    protected String mustEqualRow() {
        return "phase-4";
    }

    @Override
    protected AtlasMemoryProperties expectedSwitches() {
        return new AtlasMemoryProperties(true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, 0.88, 0.93, 0.80, 0.65, false, AtlasMemoryProperties.UserModelBudget.DEFAULTS, AtlasMemoryProperties.SynthesisBudget.DEFAULTS,
                AtlasMemoryProperties.HistoryBudget.DEFAULTS, AtlasMemoryProperties.ContextLimits.DEFAULTS, true, false, false, false);
    }
}
