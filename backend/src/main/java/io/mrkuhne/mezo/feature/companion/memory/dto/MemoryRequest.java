package io.mrkuhne.mezo.feature.companion.memory.dto;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/** Consumer-neutral input to the long-term memory platform. */
public record MemoryRequest(
        UUID userId,
        ConsumerPolicy consumerPolicy,
        String currentQuery,
        List<CompanionLlm.Turn> shortConversationHistory,
        LocalDate asOf,
        int maxTokenBudget,
        UUID conversationId,
        boolean deep,
        /**
         * Atlas 3.1 (user-model, mezo-r36n9.485.27): the facts the fact recall may bring back for this question —
         * those outside the prompt's picture. Composed ONCE by the caller on its own thread (so it sees what the
         * turn itself changed, e.g. a fact forgotten in it); {@code null} = the caller did not compose it, and
         * the fact retriever does so before the fan-out. Read only while the recall is narrowed.
         */
        Set<UUID> recallableFactIds) {

    public MemoryRequest(UUID userId, ConsumerPolicy consumerPolicy, String currentQuery,
            List<CompanionLlm.Turn> shortConversationHistory, LocalDate asOf, int maxTokenBudget,
            UUID conversationId, boolean deep) {
        this(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf, maxTokenBudget, conversationId,
                deep, null);
    }

    public MemoryRequest withRecallableFactIds(Set<UUID> ids) {
        return new MemoryRequest(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf,
                maxTokenBudget, conversationId, deep, ids);
    }
}
