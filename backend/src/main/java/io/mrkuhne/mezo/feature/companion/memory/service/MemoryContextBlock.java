package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.entity.RefsEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties.PolicyLimits;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContext;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.lifelog.ai.DerivedOperation;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Memória mindenhol S7 (bd mezo-eq85.7, spec 2026-09-06 §Part B): the shared seam EVERY non-chat
 * companion surface uses to reach the unified long-term-memory platform — one
 * {@link ConsumerPolicy} request, one audited run, one rendered {@code [Hosszú távú memória]}
 * block. Built here, reused verbatim by every Part-B task (8-12); {@link
 * io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionMemoryGateway} (Task 3) is
 * refactored into a thin caller of this same seam.
 *
 * <p>FAIL-OPEN by contract, exactly like the reflection gateway it generalises: a surface that
 * cannot reach the memory platform must still produce its message. Every failure below this
 * method is logged and turns into {@link Rendered#EMPTY} — never an exception, never a
 * half-built block.
 *
 * <p>With {@code trust-fence} on the block comes inside the data fence (mezo-r36n9.485.26): this is the one place every
 * non-chat surface gets its memories from, and the fence's own notice line tells the model what it holds.
 *
 * <p>Each {@link ConsumerPolicy} is individually switchable ({@code enabled} in {@link
 * MemoryPlatformProperties.PolicyLimits}), so one surface can be rolled back to "no memory
 * context" purely by config, without touching code or any other surface.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryContextBlock {

    private final MemoryContextService memoryContextService;
    private final MemoryPlatformProperties properties;
    private final LlmCallContextHolder llmCallContextHolder;
    private final MemoryFence memoryFence;

    /**
     * Renders the {@code [Hosszú távú memória]} block for one non-chat consumer, or {@link
     * Rendered#EMPTY} when the query is blank, the policy is disabled, or retrieval fails for any
     * reason. Wraps the retrieval in an {@link LlmCallContext} of {@code feature}/{@code
     * operation}_memory, so the surface's own retrieval is identifiable in the audit.
     *
     * <p>Correction (bd mezo-1qfzu): this javadoc used to claim the wrapped context makes the
     * embedding, rewrite and rerank calls bill to the CALLING surface. It does not, and never did.
     * {@link LlmMemoryQueryRewriter} and {@link MemoryQueryEmbedder} each deliberately stamp their
     * OWN label ({@code companion_recall/query_rewrite}, {@code companion_recall/recall_embed})
     * rather than inherit the ambient one — inheriting would re-file existing traffic and corrupt
     * the shipped cost matrix. Retrieval-side provider cost therefore lands under
     * {@code companion_recall} for every surface; only the run row itself carries the surface.
     * Per-surface retrieval cost, if it is ever wanted, is a separate piece of work.
     *
     * @param feature   the calling surface's LLM billing feature (e.g. {@code proactive_feed})
     * @param operation the calling surface's operation label — the persisted label becomes
     *                  {@code operation + "_memory"}
     * @param entityId  the domain object the call is about, or null when there is none
     */
    public Rendered render(UUID userId, ConsumerPolicy policy, String query, LocalDate asOf, boolean deep,
                           LlmCallContext caller, UUID entityId) {
        return render(userId, policy, query, asOf, deep, caller, entityId, null);
    }

    /** Atlas 4.2 (sensitivity-gate): {@code areas} instead of what the policy allows; {@code null} = the policy's. */
    public Rendered render(UUID userId, ConsumerPolicy policy, String query, LocalDate asOf, boolean deep,
                           LlmCallContext caller, UUID entityId, OpenAreas areas) {
        PolicyLimits limits = properties.limitsFor(policy);
        if (query == null || query.isBlank() || !limits.enabled()) {
            return Rendered.EMPTY;
        }
        try {
            MemoryRequest request = new MemoryRequest(
                    userId, policy, query, List.of(), asOf, limits.maxTokens(), null, deep).withAreas(areas);
            MemoryContext context = llmCallContextHolder.runWith(
                    caller.derived(DerivedOperation.MEMORY, "policy", entityId),
                    () -> memoryContextService.retrieve(request));
            return new Rendered(
                    context.promptBlock() == null ? "" : memoryFence.wrap("Emlékek", context.promptBlock()),
                    context.refs(), context.retrievalRunId());
        } catch (RuntimeException e) {
            log.warn("Memory context for {}/{} failed — surface continues without it", caller.feature(), policy, e);
            return Rendered.EMPTY;
        }
    }

    public record Rendered(String block, List<RefsEnvelope.Ref> refs, UUID retrievalRunId) {
        public static final Rendered EMPTY = new Rendered("", List.of(), null);
    }
}
