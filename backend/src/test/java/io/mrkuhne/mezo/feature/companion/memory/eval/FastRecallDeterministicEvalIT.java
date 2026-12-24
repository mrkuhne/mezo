package io.mrkuhne.mezo.feature.companion.memory.eval;

import org.springframework.test.context.TestPropertySource;

/** Atlas 4.4 (mezo-r36n9.485.15): the ranking floors and the opt-in scale check with {@code fast-recall} on. */
@TestPropertySource(properties = "mezo.companion.atlas.fast-recall=true")
class FastRecallDeterministicEvalIT extends MemoryRetrievalDeterministicEvalIT {
}
