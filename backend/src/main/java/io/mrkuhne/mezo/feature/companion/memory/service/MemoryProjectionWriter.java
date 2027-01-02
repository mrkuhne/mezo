package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryVectorEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryVectorRepository;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDate;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Idempotent projection of source narratives into canonical items and vector generations. */
@Service
@RequiredArgsConstructor
public class MemoryProjectionWriter {

    private final MemoryItemRepository itemRepository;
    private final MemoryVectorRepository vectorRepository;
    private final MemoryPlatformProperties properties;
    private final io.mrkuhne.mezo.feature.companion.config.CompanionProperties companionProperties;
    private final org.springframework.beans.factory.ObjectProvider<EmbeddingPort> embeddingPort;
    private final io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder llmCallContextHolder;
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    private final io.mrkuhne.mezo.feature.companion.memory.repository.MemorySourceRepairQuery sourceQuery;

    public record ProjectionCommand(
            UUID userId,
            String sourceKind,
            UUID sourceId,
            String title,
            String content,
            LocalDate occurredOn,
            List<String> topics,
            List<String> people,
            double salience,
            MemoryProvenanceEnvelope provenance) {
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public MemoryItemEntity upsert(ProjectionCommand command, float[] embedding) {
        if (atlas.singleStore()) {
            // with two stores the legacy row's unique key put two saves of one new source in order; here this does
            itemRepository.lockSource(command.sourceKind(), command.sourceId());
        }
        var existingSource = itemRepository.findSourceForUpdate(command.userId(), command.sourceKind(), command.sourceId());
        if (existingSource.stream().anyMatch(item -> item.getProvenance().userSuppressed())) {
            return existingSource.getFirst();
        }
        // Atlas 1.3 (forget-v2): the async projection of a chat turn can land AFTER the turn was forgotten (a relearn
        // block, a quick "felejtsd el"), past the propagation's orphan sweep. A hidden turn is suppressed, never written.
        if (atlas.forgetV2() && "chat_turn".equals(command.sourceKind())
                && sourceQuery.chatTurnHidden(command.userId(), command.sourceId())) {
            existingSource.forEach(this::suppressItem);
            return existingSource.isEmpty() ? null : existingSource.getFirst();
        }
        int max = companionProperties.embedding().embedMaxChars();
        MemoryItemEntity first = null;
        int chunkIndex = 0;
        for (int offset = 0; offset < command.content().length();) {
            int end = MemoryChunkText.end(command.content(), offset, max);
            String content = command.content().substring(offset, end);
            offset = end;
            var chunk = new ProjectionCommand(command.userId(), command.sourceKind(), command.sourceId(),
                    command.title(), content, command.occurredOn(), command.topics(), command.people(),
                    command.salience(), command.provenance());
            MemoryItemEntity item = upsertChunk(chunk, chunkIndex, chunkIndex == 0 ? embedding : null);
            if (first == null) first = item;
            chunkIndex++;
        }
        for (MemoryItemEntity stale : itemRepository.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(
                command.userId(), command.sourceKind(), command.sourceId())) {
            if (stale.getChunkIndex() >= chunkIndex) suppressItem(stale);
        }
        return first;
    }

    private MemoryItemEntity upsertChunk(ProjectionCommand command, int chunkIndex, float[] embedding) {
        String contentHash = sha256(command.content());
        MemoryItemEntity item = itemRepository
                .findByCreatedByAndSourceKindAndSourceIdAndChunkIndex(
                        command.userId(), command.sourceKind(), command.sourceId(), chunkIndex)
                .orElseGet(MemoryItemEntity::new);
        var currentVector = servingVector(item);
        if (current(item, currentVector, contentHash)) {
            return item;
        }

        if (!contentHash.equals(item.getContentHash())) {
            item.setSensitivity(null); // Atlas 4.2: the label belonged to the earlier text
        }
        item.setCreatedBy(command.userId());
        item.setSourceKind(command.sourceKind());
        item.setSourceId(command.sourceId());
        item.setChunkIndex(chunkIndex);
        item.setTitle(command.title());
        item.setContent(command.content());
        item.setSearchText(ToolText.fold(command.content()));
        item.setOccurredOn(command.occurredOn());
        item.setContentHash(contentHash);
        item.setSchemaVersion(properties.schemaVersion());
        if (item.getSensitivity() == null || command.topics() != null && !command.topics().isEmpty()) {
            item.setTopics(command.topics() == null ? List.of() : command.topics());
        }
        item.setPeople(command.people() == null ? List.of() : command.people());
        item.setSalience(BigDecimal.valueOf(command.salience()));
        item.setProvenance(command.provenance() == null
                ? MemoryProvenanceEnvelope.empty() : command.provenance());
        item.setState(MemoryItemEntity.STATE_ACTIVE);
        item.setDeleted(false);
        item = itemRepository.saveAndFlush(item);

        MemoryVectorEntity vector = currentVector == null ? new MemoryVectorEntity() : currentVector;
        vector.setCreatedBy(command.userId());
        vector.setMemoryItemId(item.getId());
        vector.setEmbeddingVersion(properties.servingEmbeddingVersion());
        vector.setProvider(properties.embeddingProvider());
        vector.setModel(properties.embeddingModel());
        vector.setDimensions((short) EmbeddingPort.DIMENSIONS);
        float[] resolvedEmbedding = embedding == null
                ? llmCallContextHolder.runWith(
                        LlmCallContext.of(
                                AiFeature.MEMORY_EMBEDDING, "document_chunk", command.sourceKind(), command.sourceId()),
                        () -> embeddingPort.getObject().embedDocuments(List.of(command.content()))).getFirst()
                : embedding;
        vector.setEmbedding(resolvedEmbedding);
        vector.setEmbeddedContentHash(contentHash);
        vector.setStatus(MemoryVectorEntity.STATUS_READY);
        vector.setFailureCode(null);
        vector.setDeleted(false);
        vectorRepository.saveAndFlush(vector);
        return item;
    }

    private MemoryVectorEntity servingVector(MemoryItemEntity item) {
        return item.getId() == null ? null : vectorRepository
                .findByOwnerItemAndVersionIncludingDeleted(
                        item.getCreatedBy(), item.getId(), properties.servingEmbeddingVersion())
                .orElse(null);
    }

    /** One chunk needs no write: the same text, and a live ready vector of the serving generation made from it. */
    private static boolean current(MemoryItemEntity item, MemoryVectorEntity vector, String contentHash) {
        return contentHash.equals(item.getContentHash())
                && vector != null
                && contentHash.equals(vector.getEmbeddedContentHash())
                && !vector.isDeleted()
                && MemoryVectorEntity.STATUS_READY.equals(vector.getStatus());
    }

    /**
     * Atlas 5.2b (single-store): would {@link #upsert} write anything for this source? The same rules, read-only:
     * never for a source the owner suppressed or a forgotten turn; otherwise yes when a chunk is new, changed, has no
     * live vector, or a chunk past the new end is still active. The note sweep charges its nightly budget by this
     * answer, so an unchanged note costs nothing.
     */
    @Transactional(readOnly = true)
    public boolean needsWrite(ProjectionCommand command) {
        var existing = itemRepository.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(
                command.userId(), command.sourceKind(), command.sourceId());
        if (existing.stream().anyMatch(item -> item.getProvenance().userSuppressed())) {
            return false;
        }
        if (atlas.forgetV2() && "chat_turn".equals(command.sourceKind())
                && sourceQuery.chatTurnHidden(command.userId(), command.sourceId())) {
            return false;
        }
        int max = companionProperties.embedding().embedMaxChars();
        int chunkIndex = 0;
        for (int offset = 0; offset < command.content().length(); chunkIndex++) {
            int end = MemoryChunkText.end(command.content(), offset, max);
            String contentHash = sha256(command.content().substring(offset, end));
            offset = end;
            int index = chunkIndex;
            var item = existing.stream().filter(candidate -> candidate.getChunkIndex() == index).findFirst();
            if (item.isEmpty() || !current(item.get(), servingVector(item.get()), contentHash)) {
                return true;
            }
        }
        int chunks = chunkIndex;
        return existing.stream().anyMatch(item -> item.getChunkIndex() >= chunks
                && !MemoryItemEntity.STATE_SUPPRESSED.equals(item.getState()));
    }

    /** Atlas 1.3 (forget-v2): the after-commit re-check of a chat_turn projection. A forget that commits while the
     *  projection is in flight passes both the pre-write check and the propagation's orphan sweep; checked again
     *  after this write committed, every ordering ends suppressed. False when nothing was hidden. */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public boolean suppressIfForgotten(UUID userId, String sourceKind, UUID sourceId) {
        if (!atlas.forgetV2() || !"chat_turn".equals(sourceKind) || !sourceQuery.chatTurnHidden(userId, sourceId)) {
            return false;
        }
        suppress(userId, sourceKind, sourceId);
        return true;
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void suppress(UUID userId, String sourceKind, UUID sourceId) {
        itemRepository.findSourceForUpdate(userId, sourceKind, sourceId)
                .forEach(this::suppressItem);
    }

    private void suppressItem(MemoryItemEntity item) {
        vectorRepository.findByCreatedByAndMemoryItemIdOrderByEmbeddingVersion(item.getCreatedBy(), item.getId())
                .forEach(vectorRepository::delete);
        vectorRepository.flush();
        item.setState(MemoryItemEntity.STATE_SUPPRESSED);
        itemRepository.saveAndFlush(item);
    }

    static String sha256(String value) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException e) {
            throw new SystemRuntimeErrorException(SystemMessage.error("INTERNAL_ERROR").build());
        }
    }
}
