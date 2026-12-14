package io.mrkuhne.mezo.feature.chataction.repository;

import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;

public interface ChatActionRepository extends JpaRepository<ChatActionEntity, UUID> {

    /** Row-locked: two quick taps serialize here, the second sees what the first one did. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<ChatActionEntity> findWithLockByIdAndCreatedByAndDeletedFalse(UUID id, UUID owner);

    List<ChatActionEntity> findByCreatedByAndMessageIdInAndDeletedFalseOrderByMessageIdAscPositionAsc(
        UUID owner, Collection<UUID> messageIds);

    /** The conversation's untapped cards of one type (a newer one replaces them); locked against a racing tap. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    List<ChatActionEntity> findByCreatedByAndConversationIdAndTypeAndStatusAndDeletedFalse(
        UUID owner, UUID conversationId, String type, String status);

    Optional<ChatActionEntity> findFirstByCreatedByAndConversationIdAndTypeAndStatusAndDeletedFalseOrderByCreatedAtDescPositionDesc(
        UUID owner, UUID conversationId, String type, String status);

    /** His latest executed cards of one type, newest first (Boop's workout for today on the Edzés page). */
    List<ChatActionEntity> findTop10ByCreatedByAndTypeAndStatusAndDeletedFalseOrderByExecutedAtDesc(UUID owner, String type,
        String status);

    /** Did he tap a card of this type since then (the workout card wants its questions answered first)? */
    boolean existsByCreatedByAndTypeAndStatusAndExecutedAtAfterAndDeletedFalse(UUID owner, String type, String status,
        Instant after);

    /** The conversation's recent cards, newest first (the prompt's block). */
    List<ChatActionEntity> findTop12ByCreatedByAndConversationIdAndCreatedAtAfterAndDeletedFalseOrderByCreatedAtDescPositionDesc(
        UUID owner, UUID conversationId, Instant after);
}
