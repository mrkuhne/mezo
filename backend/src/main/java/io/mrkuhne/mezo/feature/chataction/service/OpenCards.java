package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionStatus;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** The untapped card a correction is about. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class OpenCards {

    private final ChatActionRepository repository;
    private final OwnerToday today;

    /** The conversation's newest untapped card of this type; empty when there is none. */
    @Transactional(readOnly = true)
    public Map<String, Object> newest(UUID owner, UUID conversationId, String type) {
        return repository.findFirstByCreatedByAndConversationIdAndTypeAndStatusAndDeletedFalseOrderByCreatedAtDescPositionDesc(
                owner, conversationId, type, ChatActionStatus.PENDING.wire())
            .filter(a -> a.getExpiresAt().isAfter(today.now())) // expiry is worked out when read, not stored
            .map(ChatActionEntity::getPayload).orElse(Map.of());
    }
}
