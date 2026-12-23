package io.mrkuhne.mezo.feature.companion.memory.dto;

import io.mrkuhne.mezo.feature.companion.entity.RefsEnvelope;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/** Structured and prompt-ready result of one long-term-memory retrieval run. */
public record MemoryContext(
        List<MemoryContextItem> items,
        String promptBlock,
        List<RefsEnvelope.Ref> refs,
        UUID retrievalRunId,
        UUID traceId,
        /** Atlas 4.1: indexes of {@code items} the prompt block carries shortened (the items keep their whole text). */
        Set<Integer> shortened) {

    public MemoryContext(List<MemoryContextItem> items, String promptBlock, List<RefsEnvelope.Ref> refs,
            UUID retrievalRunId, UUID traceId) {
        this(items, promptBlock, refs, retrievalRunId, traceId, Set.of());
    }

    public static final MemoryContext EMPTY = new MemoryContext(List.of(), "", List.of(), null, null);
}
