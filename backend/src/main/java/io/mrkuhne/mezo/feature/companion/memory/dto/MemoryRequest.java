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
        OpenAreas areas,
        /** Atlas 4.4 (fast-recall): the question's embedding the caller already started; {@code null} = not started. */
        QueryEmbedding embedding,
        /** mezo-r36n9.485.51: nobody waits for this recall though its policy is one where someone does — the search tool
         *  while Atlas writes a message of its own. */
        boolean background) {

    public MemoryRequest(UUID userId, ConsumerPolicy consumerPolicy, String currentQuery,
            List<CompanionLlm.Turn> shortConversationHistory, LocalDate asOf, int maxTokenBudget,
            UUID conversationId, boolean deep, Set<UUID> recallableFactIds, RecallPlan plan, OpenAreas areas) {
        this(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf, maxTokenBudget, conversationId,
                deep, recallableFactIds, plan, areas, null, false);
    }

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
                maxTokenBudget, conversationId, deep, ids, plan, areas, embedding, background);
    }

    public MemoryRequest withAreas(OpenAreas open) {
        return new MemoryRequest(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf,
                maxTokenBudget, conversationId, deep, recallableFactIds, plan, open, embedding, background);
    }

    public MemoryRequest withEmbedding(QueryEmbedding started) {
        return new MemoryRequest(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf,
                maxTokenBudget, conversationId, deep, recallableFactIds, plan, areas, started, background);
    }

    public MemoryRequest inBackground() {
        return new MemoryRequest(userId, consumerPolicy, currentQuery, shortConversationHistory, asOf,
                maxTokenBudget, conversationId, deep, recallableFactIds, plan, areas, embedding, true);
    }

    /** Whether a person waits for this recall: decides the retrievers' time budget and the embedding's cost label. */
    public boolean someoneWaits() {
        return !background && consumerPolicy.someoneWaits();
    }
}
