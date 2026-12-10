package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryRetrievalFeedbackEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryRetrievalResultEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryRetrievalRunEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryVectorEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.ScoreBreakdownEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryRetrievalFeedbackRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryRetrievalResultRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryRetrievalRunRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryVectorRepository;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.HexFormat;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

@TestComponent
@RequiredArgsConstructor
public class MemoryItemPopulator {

    private final MemoryItemRepository itemRepository;
    private final MemoryVectorRepository vectorRepository;
    private final MemoryRetrievalRunRepository runRepository;
    private final MemoryRetrievalResultRepository resultRepository;
    private final MemoryRetrievalFeedbackRepository feedbackRepository;

    public MemoryItemEntity item(UUID createdBy, String sourceKind, UUID sourceId,
                                 String content, LocalDate occurredOn) {
        return item(createdBy, sourceKind, sourceId, null, content, occurredOn,
                new String[0], new String[0], MemoryProvenanceEnvelope.empty());
    }

    public MemoryItemEntity item(UUID createdBy, String sourceKind, UUID sourceId,
                                 String title, String content, LocalDate occurredOn,
                                 String[] topics, String[] people,
                                 MemoryProvenanceEnvelope provenance) {
        MemoryItemEntity entity = new MemoryItemEntity();
        entity.setCreatedBy(createdBy);
        entity.setSourceKind(sourceKind);
        entity.setSourceId(sourceId);
        entity.setTitle(title);
        entity.setContent(content);
        entity.setSearchText(ToolText.fold(content));
        entity.setOccurredOn(occurredOn);
        entity.setContentHash(sha256(content));
        entity.setSchemaVersion(1);
        entity.setTopics(Arrays.asList(topics));
        entity.setPeople(Arrays.asList(people));
        entity.setProvenance(provenance);
        return itemRepository.saveAndFlush(entity);
    }

    public MemoryVectorEntity vector(MemoryItemEntity item, String embeddingVersion, float[] embedding) {
        MemoryVectorEntity entity = new MemoryVectorEntity();
        entity.setCreatedBy(item.getCreatedBy());
        entity.setMemoryItemId(item.getId());
        entity.setEmbeddingVersion(embeddingVersion);
        entity.setProvider("google");
        entity.setModel("gemini-embedding-001");
        entity.setEmbedding(embedding);
        entity.setEmbeddedContentHash(item.getContentHash());
        entity.setStatus(MemoryVectorEntity.STATUS_READY);
        return vectorRepository.saveAndFlush(entity);
    }

    /**
     * Full control over the three facts the explorer's map and health reads filter on (mezo-4qyt):
     * the vector status, its failure code, and whether {@code embedded_content_hash} still matches
     * the item's — a mismatch is the "present but ANN-ineligible" stale row the health view exists
     * to expose.
     */
    public MemoryVectorEntity vector(MemoryItemEntity item, String embeddingVersion, float[] embedding,
                                     String status, String failureCode, String embeddedContentHash) {
        MemoryVectorEntity entity = new MemoryVectorEntity();
        entity.setCreatedBy(item.getCreatedBy());
        entity.setMemoryItemId(item.getId());
        entity.setEmbeddingVersion(embeddingVersion);
        entity.setProvider("google");
        entity.setModel("gemini-embedding-001");
        entity.setEmbedding(embedding);
        entity.setEmbeddedContentHash(
                embeddedContentHash == null ? item.getContentHash() : embeddedContentHash);
        entity.setStatus(status);
        entity.setFailureCode(failureCode);
        return vectorRepository.saveAndFlush(entity);
    }

    public MemoryRetrievalRunEntity run(UUID createdBy, UUID traceId) {
        return run(createdBy, traceId, "NEW", "Hogyan aludtam futás után?",
                Map.of("denseCandidates", 1));
    }

    /**
     * Full control over the two facts the admin explorer reads off a run (mezo-4qyt): the serving
     * mode (a SHADOW run never reaches the model, so it can carry no prompt imprint) and the
     * retriever trace (the per-retriever duration/candidate/error strip).
     */
    public MemoryRetrievalRunEntity run(UUID createdBy, UUID traceId, String servingMode,
                                        String rawQuery, Map<String, Object> retrieverTrace) {
        return run(createdBy, traceId, "CHAT_AMBIENT", servingMode, rawQuery, retrieverTrace);
    }

    /** The same run under an explicit consumer policy (the fact-use tests read it, mezo-r36n9.319). */
    public MemoryRetrievalRunEntity run(UUID createdBy, UUID traceId, String consumerPolicy, String servingMode,
                                        String rawQuery, Map<String, Object> retrieverTrace) {
        MemoryRetrievalRunEntity entity = new MemoryRetrievalRunEntity();
        entity.setCreatedBy(createdBy);
        entity.setConsumerPolicy(consumerPolicy);
        entity.setQueryMode("RAW");
        entity.setRawQuery(rawQuery);
        entity.setEmbeddingVersion("gemini-embedding-001-768-v1");
        entity.setServingMode(servingMode);
        entity.setDurationMs(12L);
        entity.setRetrieverTrace(retrieverTrace);
        entity.setTraceId(traceId);
        return runRepository.saveAndFlush(entity);
    }

    public MemoryRetrievalResultEntity result(UUID createdBy, MemoryRetrievalRunEntity run,
                                               MemoryItemEntity item, int rank, boolean selected,
                                               ScoreBreakdownEnvelope scoreBreakdown) {
        return result(createdBy, run, "memory_item", item.getSourceId(), item, rank, selected,
                item.getContent(), item.getOccurredOn(), scoreBreakdown);
    }

    public MemoryRetrievalResultEntity result(UUID createdBy, MemoryRetrievalRunEntity run,
                                               String candidateKind, UUID candidateRefId,
                                               MemoryItemEntity item, int rank, boolean selected,
                                               String content, LocalDate occurredOn,
                                               ScoreBreakdownEnvelope scoreBreakdown) {
        MemoryRetrievalResultEntity entity = new MemoryRetrievalResultEntity();
        entity.setCreatedBy(createdBy);
        entity.setRunId(run.getId());
        entity.setCandidateKind(candidateKind);
        entity.setCandidateRefId(candidateRefId);
        entity.setMemoryItemId(item == null ? null : item.getId());
        entity.setRank(rank);
        entity.setSelected(selected);
        entity.setContentSnapshot(content);
        entity.setOccurredOn(occurredOn);
        entity.setScoreBreakdown(scoreBreakdown);
        return resultRepository.saveAndFlush(entity);
    }

    public MemoryRetrievalFeedbackEntity feedback(UUID createdBy, MemoryRetrievalRunEntity run,
                                                   MemoryRetrievalResultEntity result,
                                                   MemoryItemEntity item, String action) {
        MemoryRetrievalFeedbackEntity entity = new MemoryRetrievalFeedbackEntity();
        entity.setCreatedBy(createdBy);
        entity.setRunId(run.getId());
        entity.setResultId(result.getId());
        entity.setMemoryItemId(item.getId());
        entity.setAction(action);
        return feedbackRepository.saveAndFlush(entity);
    }

    private static String sha256(String value) {
        try {
            return HexFormat.of().formatHex(
                    MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 must be available", e);
        }
    }
}
