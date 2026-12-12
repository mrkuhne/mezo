package io.mrkuhne.mezo.feature.atlas.view.service;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasBlockComposer;
import io.mrkuhne.mezo.feature.atlas.view.ViewDraft;
import io.mrkuhne.mezo.feature.atlas.view.entity.AtlasMessageViewEntity;
import io.mrkuhne.mezo.feature.atlas.view.repository.AtlasMessageViewRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/** Saves the view of a chat answer (one row per answer) and reads it back. */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class AtlasViewStore {

    /** Lenient on read: a stored view must stay readable after the contract grows. */
    private static final JsonMapper MAPPER = JsonMapper.builder().disable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES).build();

    private final AtlasMessageViewRepository repository;
    private final AtlasBlockComposer composer;

    /** Merges the turn's drafts (blocks in call order, up to the response cap) and saves them under the answer. */
    @Transactional
    public AtlasResponse store(UUID owner, UUID conversationId, UUID messageId, List<Object> drafts) {
        List<AtlasBlock> blocks = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>();
        for (Object draft : drafts == null ? List.of() : drafts) {
            if (draft instanceof ViewDraft d) {
                blocks.addAll(d.response().getBlocks());
                evidence.addAll(d.response().getEvidence());
            }
        }
        if (blocks.isEmpty()) {
            return null;
        }
        AtlasResponse merged = composer.wrap(blocks, evidence);
        if (merged.getBlocks().isEmpty()) {
            return null;
        }
        AtlasMessageViewEntity row = new AtlasMessageViewEntity();
        row.setCreatedBy(owner);
        row.setConversationId(conversationId);
        row.setMessageId(messageId);
        row.setSchemaVersion(merged.getSchemaVersion());
        row.setPayload(MAPPER.convertValue(merged, new tools.jackson.core.type.TypeReference<HashMap<String, Object>>() { }));
        repository.save(row);
        return merged;
    }

    @Transactional(readOnly = true)
    public Map<UUID, AtlasResponse> forMessages(UUID owner, Collection<UUID> messageIds) {
        if (messageIds == null || messageIds.isEmpty()) {
            return Map.of();
        }
        Map<UUID, AtlasResponse> out = new HashMap<>();
        for (AtlasMessageViewEntity row : repository.findByCreatedByAndMessageIdIn(owner, messageIds)) {
            try {
                out.put(row.getMessageId(), MAPPER.convertValue(row.getPayload(), AtlasResponse.class));
            } catch (RuntimeException e) {
                log.warn("Stored atlas view unreadable: message={} error={}", row.getMessageId(), e.getClass().getSimpleName());
            }
        }
        return out;
    }
}
