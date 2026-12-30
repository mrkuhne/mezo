package io.mrkuhne.mezo.feature.companion.memory;

import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.485.50: every boundary of the hybrid retrievers holds with the bounded word search, as in production. */
@TestPropertySource(properties = "mezo.companion.atlas.bounded-word-search=true")
class BoundedWordSearchHybridMemoryRetrieverIT extends FastRecallHybridMemoryRetrieverIT {
}
