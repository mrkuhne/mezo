package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionProperties;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionStatus;
import io.mrkuhne.mezo.feature.chataction.mapper.ChatActionMapper;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * The owner's tap on a card (mezo-r36n9.407). Each call is one transaction under the card's row lock: the domain write
 * and the card's new state commit together, so a card is executed exactly once and never reads done without its write.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ChatActionsEnabled
public class ChatActionService {

    /** What he set on the card does not work, but the card itself still does: he can pick something else. */
    private static final java.util.Set<String> EDIT_REFUSED = java.util.Set.of("CHAT_ACTION_SUPPLEMENT_THERE", "CHAT_ACTION_NOTHING_CHANGES");

    private final ChatActionRepository repository;
    private final ChatActionHandlers handlers;
    private final ChatActionMapper mapper;
    private final ChatActionProperties properties;
    private final OwnerToday today;
    private final PlatformTransactionManager transactionManager;
    private final CustomWorkoutActionHandler customWorkouts;

    /** Boop's workout for today, saved and not started yet; null when there is none (mezo-r36n9.449). */
    @org.springframework.transaction.annotation.Transactional(readOnly = true)
    public ChatAction todayWorkout(UUID owner) {
        return customWorkouts.waitingToday(owner).map(c -> mapper.toDto(c, today.now())).orElse(null);
    }

    /**
     * Executes an untapped (or put away) card. One already executed, replaced, undone or expired comes back as it is:
     * a repeated tap changes nothing. A card the world has moved past is marked expired, with nothing written.
     *
     * @param edited the card as the owner changed it; null = as proposed
     */
    public ChatAction confirm(UUID owner, UUID id, Map<String, Object> edited) {
        try {
            return inTransaction(() -> execute(owner, id, edited));
        } catch (SystemRuntimeErrorException e) {
            // The failed attempt is rolled back as a whole, so marking the card is a transaction of its own.
            boolean badEdit = edited != null && (e.getStatus() == HttpStatus.BAD_REQUEST || EDIT_REFUSED.contains(e.getMessage()));
            if (badEdit || !e.getStatus().is4xxClientError() || e.getStatus() == HttpStatus.TOO_MANY_REQUESTS) {
                throw e;
            }
            log.info("Chat action {} no longer fits: {}", id, e.getMessage());
            return inTransaction(() -> expire(owner, id, e));
        }
    }

    private ChatAction execute(UUID owner, UUID id, Map<String, Object> edited) {
        ChatActionEntity card = locked(owner, id);
        Instant now = today.now();
        ChatActionStatus status = ChatActionMapper.statusAt(card, now);
        if (status != ChatActionStatus.PENDING && status != ChatActionStatus.DISMISSED) {
            return mapper.toDto(card, now);
        }
        ChatActionHandler handler = handlers.require(card.getType());
        Map<String, Object> payload = handler.prepare(owner, edited == null ? card.getPayload() : edited);
        Map<String, Object> undo = handler.execute(owner, card.getId(), payload);
        card.setPayload(payload);
        card.setUndo(undo);
        card.setExecutedAt(now.truncatedTo(ChronoUnit.MICROS)); // what the database keeps, so a repeated tap tells the same time
        return saved(card, ChatActionStatus.DONE, now);
    }

    private ChatAction expire(UUID owner, UUID id, SystemRuntimeErrorException cause) {
        ChatActionEntity card = repository.findWithLockByIdAndCreatedByAndDeletedFalse(id, owner).orElseThrow(() -> cause);
        Instant now = today.now();
        ChatActionStatus status = ChatActionStatus.of(card.getStatus());
        if (status != ChatActionStatus.PENDING && status != ChatActionStatus.DISMISSED) {
            return mapper.toDto(card, now); // another tap got there first
        }
        // a field error names a form field, which means nothing on a card that was never edited
        String code = cause.getStatus() == HttpStatus.BAD_REQUEST || cause.getStatus() == HttpStatus.NOT_FOUND
            ? ChatActionErrors.DAY_PASSED : cause.getMessage();
        card.setReason(code.length() > 64 ? ChatActionErrors.DAY_PASSED : code);
        return saved(card, ChatActionStatus.EXPIRED, now);
    }

    /** Takes an executed card back; {@code 409} past the window or when the item was changed elsewhere since. */
    public ChatAction undo(UUID owner, UUID id) {
        return inTransaction(() -> {
            ChatActionEntity card = locked(owner, id);
            Instant now = today.now();
            if (ChatActionStatus.of(card.getStatus()) != ChatActionStatus.DONE) {
                return mapper.toDto(card, now);
            }
            if (card.getUndo() == null || card.getExecutedAt().plus(properties.undoWindow()).isBefore(now)) {
                throw ChatActionErrors.stale(ChatActionErrors.UNDO_EXPIRED);
            }
            handlers.require(card.getType()).undo(owner, card.getPayload(), card.getUndo());
            return saved(card, ChatActionStatus.UNDONE, now);
        });
    }

    /** "Mégse": the card is put away, a later tap still works until it expires. */
    public ChatAction dismiss(UUID owner, UUID id) {
        return inTransaction(() -> {
            ChatActionEntity card = locked(owner, id);
            Instant now = today.now();
            return ChatActionMapper.statusAt(card, now) == ChatActionStatus.PENDING
                ? saved(card, ChatActionStatus.DISMISSED, now) : mapper.toDto(card, now);
        });
    }

    private ChatActionEntity locked(UUID owner, UUID id) {
        return repository.findWithLockByIdAndCreatedByAndDeletedFalse(id, owner)
            .orElseThrow(ChatActionErrors::notFound);
    }

    private ChatAction saved(ChatActionEntity card, ChatActionStatus status, Instant now) {
        card.setStatus(status.wire());
        card.setUpdatedAt(now);
        return mapper.toDto(repository.saveAndFlush(card), now);
    }

    private <T> T inTransaction(java.util.function.Supplier<T> work) {
        return new TransactionTemplate(transactionManager).execute(tx -> work.get());
    }
}
