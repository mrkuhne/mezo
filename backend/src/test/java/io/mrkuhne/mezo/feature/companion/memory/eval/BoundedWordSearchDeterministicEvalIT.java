package io.mrkuhne.mezo.feature.companion.memory.eval;

import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.485.50: the ranking floors and the opt-in scale check with the bounded word search, as in production. */
@TestPropertySource(properties = {
    "mezo.companion.atlas.fast-recall=true",
    "mezo.companion.atlas.bounded-word-search=true"
})
class BoundedWordSearchDeterministicEvalIT extends MemoryRetrievalDeterministicEvalIT {
}
