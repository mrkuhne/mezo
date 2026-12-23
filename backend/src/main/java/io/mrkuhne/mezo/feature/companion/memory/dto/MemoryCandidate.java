package io.mrkuhne.mezo.feature.companion.memory.dto;

import java.time.LocalDate;
import java.util.UUID;

/**
 * Retriever-neutral candidate with stable identity, source metadata and local evidence.
 * {@code memoryItemId} is absent for fact/graph candidates; {@code occurredOn} is absent when the
 * source (currently a graph edge) has no honest event date.
 */
public record MemoryCandidate(
        String retriever,
        String candidateKind,
        UUID stableId,
        UUID memoryItemId,
        UUID sourceId,
        String sourceKind,
        String label,
        String content,
        LocalDate occurredOn,
        double localScore,
        boolean pinned,
        boolean conflicting,
        double salience,
        /** Conversation-level diversity key; populated for chat-turn projections. */
        UUID diversityGroupId,
        /** Exact unresolved fact counterpart; absent for standalone graph conflict edges. */
        UUID conflictingWithId) {

    /** The same candidate saying less (Atlas 4.2: a summary without the sentences of a closed area). */
    public MemoryCandidate withContent(String text) {
        return new MemoryCandidate(retriever, candidateKind, stableId, memoryItemId, sourceId, sourceKind, label, text,
                occurredOn, localScore, pinned, conflicting, salience, diversityGroupId, conflictingWithId);
    }
}
