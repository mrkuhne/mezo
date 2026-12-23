package io.mrkuhne.mezo.feature.companion.memory.dto;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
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
        Set<UUID> recallableFactIds,
        /** Atlas 4.1 (context-budget): how the recall fills its share of the prompt; {@code null} = as before. */
        RecallPlan plan,
        /** Atlas 4.2 (sensitivity-gate): the areas the caller knows to be open; {@code null} = decided by the consumer
         *  policy and the question. Read only while the gate is on. */
        OpenAreas areas) {

    public MemoryRequest(UUID userId, ConsumerPolicy consumerPolicy, String currentQuery,
            List<CompanionLlm.Turn> shortConversationHistory, LocalDate asOf, int maxTokenBudget,
            UUID conversationId, boolean deep, Set<UUID> recallableFactIds, RecallPlan plan) {
        this(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf, maxTokenBudget, conversationId,
                deep, recallableFactIds, plan, null);
    }

    public MemoryRequest(UUID userId, ConsumerPolicy consumerPolicy, String currentQuery,
            List<CompanionLlm.Turn> shortConversationHistory, LocalDate asOf, int maxTokenBudget,
            UUID conversationId, boolean deep, Set<UUID> recallableFactIds) {
        this(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf, maxTokenBudget, conversationId,
                deep, recallableFactIds, null);
    }

    public MemoryRequest(UUID userId, ConsumerPolicy consumerPolicy, String currentQuery,
            List<CompanionLlm.Turn> shortConversationHistory, LocalDate asOf, int maxTokenBudget,
            UUID conversationId, boolean deep) {
        this(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf, maxTokenBudget, conversationId,
                deep, null, null);
    }

    public MemoryRequest withRecallableFactIds(Set<UUID> ids) {
        return new MemoryRequest(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf,
                maxTokenBudget, conversationId, deep, ids, plan, areas);
    }

    public MemoryRequest withAreas(OpenAreas open) {
        return new MemoryRequest(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf,
                maxTokenBudget, conversationId, deep, recallableFactIds, plan, open);
    }
}
