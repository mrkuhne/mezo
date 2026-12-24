package io.mrkuhne.mezo.feature.companion.memory;

import org.springframework.test.context.TestPropertySource;

/** Atlas 4.4 (mezo-r36n9.485.15): every boundary of the hybrid retrievers holds with the rank-first search. */
@TestPropertySource(properties = "mezo.companion.atlas.fast-recall=true")
class FastRecallHybridMemoryRetrieverIT extends HybridMemoryRetrieverIT {
}
