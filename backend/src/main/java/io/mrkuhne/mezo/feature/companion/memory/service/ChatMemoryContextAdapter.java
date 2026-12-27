package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.RefsEnvelope;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphPromptAssembler;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContext;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContextItem;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.companion.memory.dto.QueryEmbedding;
import io.mrkuhne.mezo.feature.companion.memory.dto.QueryMode;
import io.mrkuhne.mezo.feature.companion.memory.dto.RecallPlan;
import io.mrkuhne.mezo.feature.companion.memory.dto.RetrievalServingMode;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.service.PromptMemoryAssembler;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** One rollout-aware boundary between chat orchestration and long-term memory retrieval. */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ChatMemoryContextAdapter {

    private final KnowledgeFactService knowledgeFactService;
    private final SensitivityGate gate;
    private final PromptMemoryAssembler promptMemoryAssembler;
    private final ObjectProvider<GraphPromptAssembler> graphPromptAssembler;
    private final MemoryContextService memoryContextService;
    private final MemoryShadowRunner shadowRunner;
    private final MemoryPlatformProperties properties;
    private final MemoryQueryAnalyzer queryAnalyzer;
    private final MemoryQueryEmbedder queryEmbedder;
    private final AtlasMemoryProperties atlas;
    private final RecallFallbackCounter fallbacks;

    /**
     * Atlas 4.4 (fast-recall): sends the question's embedding off while the turn reads everything else. {@code null}
     * when there is nothing to gain: switched off, the old recall serves, the question needs no memory, or it leans on
     * the conversation and is rewritten before it is searched.
     */
    public QueryEmbedding startEmbedding(String question, List<CompanionLlm.Turn> history) {
        if (!atlas.fastRecall() || properties.servingMode() != RetrievalServingMode.NEW
                || queryAnalyzer.analyze(question, history, atlas.queryIntent()).mode() != QueryMode.SELF_CONTAINED) {
            return null;
        }
        return queryEmbedder.start(question).orElse(null);
    }

    public ChatMemoryPayload resolve(
            UUID userId,
            UUID conversationId,
            String query,
            List<CompanionLlm.Turn> history,
            LocalDate today) {
        return resolve(userId, conversationId, query, history, today, null);
    }

    /**
     * {@code recallableFactIds} (mezo-r36n9.485.27): the facts outside the turn's picture, when the caller already
     * composed it — {@code null} leaves it to the fact retriever.
     */
    public ChatMemoryPayload resolve(
            UUID userId,
            UUID conversationId,
            String query,
            List<CompanionLlm.Turn> history,
            LocalDate today,
            java.util.Set<UUID> recallableFactIds) {
        return resolve(userId, conversationId, query, history, today, recallableFactIds, null);
    }

    /** Atlas 4.1 (context-budget): {@code plan} is the recall's share of the prompt — {@code null} = as before. */
    public ChatMemoryPayload resolve(
            UUID userId,
            UUID conversationId,
            String query,
            List<CompanionLlm.Turn> history,
            LocalDate today,
            java.util.Set<UUID> recallableFactIds,
            RecallPlan plan) {
        return resolve(userId, conversationId, query, history, today, recallableFactIds, plan, null);
    }

    /** Atlas 4.4 (fast-recall): {@code embedding} is what {@link #startEmbedding} started — {@code null} = nothing. */
    public ChatMemoryPayload resolve(
            UUID userId,
            UUID conversationId,
            String query,
            List<CompanionLlm.Turn> history,
            LocalDate today,
            java.util.Set<UUID> recallableFactIds,
            RecallPlan plan,
            QueryEmbedding embedding) {
        return resolve(new MemoryRequest(
                userId, ConsumerPolicy.CHAT_AMBIENT, query, List.copyOf(history), today,
                properties.serving().chatMaxTokens(), conversationId, false, recallableFactIds, plan)
                .withEmbedding(embedding));
    }

    /** The search tool's recall (Atlas 4.2): {@code areas} = what the conversation and the tool's own query open. */
    public ChatMemoryPayload search(UUID userId, UUID conversationId, String query, List<CompanionLlm.Turn> history,
            LocalDate today, OpenAreas areas) {
        return resolve(new MemoryRequest(
                userId, ConsumerPolicy.CHAT_AMBIENT, query, List.copyOf(history), today,
                properties.serving().chatMaxTokens(), conversationId, false, null, null, areas));
    }

    private ChatMemoryPayload resolve(MemoryRequest request) {
        return switch (properties.servingMode()) {
            case OLD -> legacy(request);
            case SHADOW -> {
                ChatMemoryPayload served = legacy(request);
                shadowRunner.submit(request);
                yield served;
            }
            case NEW -> unifiedOrLegacy(request);
        };
    }

    private ChatMemoryPayload unifiedOrLegacy(MemoryRequest request) {
        try {
            MemoryContext context = memoryContextService.retrieveForServing(request);
            List<RecalledMemoriesEnvelope.Item> items = context.items().stream()
                    .map(item -> disclosed(context.retrievalRunId(), item))
                    .toList();
            return new ChatMemoryPayload("", context.promptBlock(), "", context.refs(),
                    RecalledMemoriesEnvelope.ofOrNull(items), context.shortened());
        } catch (RuntimeException exception) {
            log.warn("Unified memory retrieval failed for conversation {}; falling back to legacy context",
                    request.conversationId(), exception);
            fallbacks.increment(); // Atlas 5.1: the health check reports it (signal retrieval_fallback)
            return legacy(request);
        }
    }

    private ChatMemoryPayload legacy(MemoryRequest request) {
        UUID userId = request.userId();
        String query = request.currentQuery();
        if (gate.on()) {
            // Atlas 4.2 (sensitivity-gate): the old recall and the graph know no labels, so they stay out — the facts
            // the question's areas allow are what is left without the unified recall
            OpenAreas areas = request.areas() != null ? request.areas()
                    : gate.forQuestion(userId, request.conversationId(), query);
            return new ChatMemoryPayload(knowledgeFactService.renderPromptBlock(userId, areas), "", "", List.of(), null);
        }
        PromptMemoryAssembler.AmbientRecall recalled =
                promptMemoryAssembler.recall(userId, request.conversationId(), query, request.asOf());
        GraphPromptAssembler.GraphContext graph = graphContext(userId, query);
        return new ChatMemoryPayload(
                knowledgeFactService.renderPromptBlock(userId), recalled.block(), graph.block(),
                ambientRefs(recalled, graph), RecalledMemoriesEnvelope.ofOrNull(recalled.items()));
    }

    private GraphPromptAssembler.GraphContext graphContext(UUID userId, String query) {
        if (atlas.fastRecall()) {
            return GraphPromptAssembler.GraphContext.EMPTY; // Atlas 4.4: the chat recall runs without the graph
        }
        GraphPromptAssembler assembler = graphPromptAssembler.getIfAvailable();
        return assembler == null ? GraphPromptAssembler.GraphContext.EMPTY : assembler.assemble(userId, query);
    }

    private static List<RefsEnvelope.Ref> ambientRefs(
            PromptMemoryAssembler.AmbientRecall recalled, GraphPromptAssembler.GraphContext graph) {
        if (graph.refs().isEmpty()) {
            return recalled.refs();
        }
        List<RefsEnvelope.Ref> refs = new ArrayList<>(recalled.refs());
        refs.addAll(graph.refs());
        return List.copyOf(refs);
    }

    private static RecalledMemoriesEnvelope.Item disclosed(UUID retrievalRunId, MemoryContextItem item) {
        return new RecalledMemoriesEnvelope.Item(
                item.sourceKind(), item.sourceId(), item.occurredOn(), item.label(), item.content(),
                Math.clamp(item.score().finalScore(), 0.0, 1.0), retrievalRunId,
                item.retrievalResultId(), item.memoryItemId(), item.indicator());
    }

    public record ChatMemoryPayload(
            String factsBlock,
            String memoriesBlock,
            String graphBlock,
            List<RefsEnvelope.Ref> refs,
            RecalledMemoriesEnvelope recalled,
            /** Atlas 4.1: indexes of the recalled items the block carries shortened. */
            java.util.Set<Integer> shortened) {

        public ChatMemoryPayload(String factsBlock, String memoriesBlock, String graphBlock,
                List<RefsEnvelope.Ref> refs, RecalledMemoriesEnvelope recalled) {
            this(factsBlock, memoriesBlock, graphBlock, refs, recalled, java.util.Set.of());
        }

        /** Nothing was resolved — the turn deliberately skipped retrieval (spec 2026-09-16 §6.5). */
        public static ChatMemoryPayload empty() {
            return new ChatMemoryPayload("", "", "", List.of(), null);
        }
    }
}
