package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import org.springframework.context.annotation.Import;
import org.springframework.test.context.TestPropertySource;

/** Atlas 1.4 (mezo-r36n9.485.4): {@link AtlasMemoryIsolationIT} with every phase-1 switch on. */
@Import(AtlasMemoryScenarioEvalIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.trust-fence=true",
    "mezo.companion.atlas.user-only-evidence=true",
    "mezo.companion.atlas.tool-parity=true"
})
class AtlasMemoryIsolationAllOnIT extends AtlasMemoryIsolationIT {
}
