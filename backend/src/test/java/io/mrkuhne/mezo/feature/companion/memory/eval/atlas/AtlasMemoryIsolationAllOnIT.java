package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import org.springframework.context.annotation.Import;
import org.springframework.test.context.TestPropertySource;

/** Atlas 1.4 (mezo-r36n9.485.4): {@link AtlasMemoryIsolationIT} with every phase-1 switch on — and, since Atlas 3.1
 *  (mezo-r36n9.485.9), with the facts served as the user-model picture (compact, detail, recalled), and since Atlas 4.1 under one context budget. */
@Import(AtlasMemoryScenarioEvalIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.trust-fence=true",
    "mezo.companion.atlas.user-only-evidence=true",
    "mezo.companion.atlas.tool-parity=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.context-budget=true",
    "mezo.companion.atlas.query-intent=true",
    "mezo.companion.atlas.sensitivity-gate=true",
    "mezo.companion.atlas.fast-recall=true"
})
class AtlasMemoryIsolationAllOnIT extends AtlasMemoryIsolationIT {
}
