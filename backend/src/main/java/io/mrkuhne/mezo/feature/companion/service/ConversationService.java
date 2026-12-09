package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.ConversationRenameRequest;
import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.repository.AiConversationRepository;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ConversationService {

    private final AiConversationRepository conversationRepository;
    private final AiMessageRepository messageRepository;
    private final CompanionMapper mapper;
    /**
     * mezo-p2tr: {@link ChatService} already depends on {@code ConversationService} (its own
     * ownership check), so a direct field here would be a constructor-injection cycle — the
     * {@code ObjectProvider} lazy-lookup breaks it (resolved only when {@link #create} actually
     * needs it, well after both beans exist).
     */
    private final ObjectProvider<ChatService> chatService;
    /** mezo-eq85.3 — ownership gate for a seeded conversation's hypothesis. */
    private final PatternRepository patternRepository;
    /** Boop B3 (mezo-r36n9.13) — a Boop conversation is titled with the owner's date. */
    private final OwnerToday ownerToday;
    /** mezo-r36n9.313 — the photos sent in a conversation are deleted with it. */
    private final io.mrkuhne.mezo.common.image.ImageStore imageStore;

    /** "2026. november 12." — the title of the day's Boop conversation (spec §7.6). */
    static final DateTimeFormatter BOOP_TITLE = DateTimeFormatter.ofPattern("yyyy. MMMM d.", Locale.of("hu"));

    public List<ConversationResponse> list(UUID userId) {
        return conversationRepository.findAllOwned(userId).stream()
                .map(mapper::toConversationResponse)
                .toList();
    }

    /**
     * mezo-p2tr: an optional {@code context} anchors the conversation to one ISO-Monday week or
     * one day inside it — persisted on the row, then (only when present) the server generates the
     * opening turn ({@link ChatService#openingTurn}) so Mezo speaks first about that week/day. A
     * plain {@code request == null} (or {@code context == null}) call is unchanged.
     */
    @Transactional
    public ConversationResponse create(UUID userId, CreateConversationRequest request) {
        AiConversationEntity conversation = new AiConversationEntity();
        conversation.setCreatedBy(userId);
        var context = request == null ? null : request.getContext();
        // Boop B3 (mezo-r36n9.13): absent channel = web, the unchanged behaviour
        if (request != null && request.getChannel() != null) {
            conversation.setChannel(request.getChannel().getValue());
            if (conversation.isBoop() && request.getTitle() != null && !request.getTitle().isBlank()) {
                // mezo-r36n9.18: a titled Boop conversation is a separate thread — whole history, deletable
                conversation.setTitle(truncateTitle(request.getTitle().strip()));
            } else if (conversation.isBoop()) {
                // one conversation per day: named after the day, never after its first question
                String today = BOOP_TITLE.format(ownerToday.today());
                // find-or-create (mezo-r36n9.18 review): two questions queued offline both ask for "today's" one
                var existing = conversationRepository
                        .findFirstByCreatedByAndChannelAndDailyTrueAndTitleAndDeletedFalseOrderByCreatedAtAsc(
                                userId, conversation.getChannel(), today);
                if (existing.isPresent()) {
                    return mapper.toConversationResponse(existing.get());
                }
                conversation.setTitle(today);
                conversation.setDaily(true);
            }
        }
        if (context != null) {
            conversation.setContextKind(context.getKind());
            conversation.setContextDate(context.getDate());
        }
        UUID seedPatternId = request == null ? null : request.getSeedPatternId();
        if (seedPatternId != null) {
            // Ownership gate BEFORE anything is written: 404 for missing OR foreign (house idiom).
            var pattern = patternRepository
                    .findByIdAndCreatedByAndDeletedFalse(seedPatternId, userId)
                    .filter(p -> !p.isForgotten()) // S6: a forgotten row seeds nothing
                    .orElseThrow(() -> new SystemRuntimeErrorException(
                            SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
            conversation.setSeedPatternId(seedPatternId);
            // The thread is ABOUT the hypothesis, so it is named after it — the first user message
            // must not overwrite that (touchConversation only titles an untitled thread).
            conversation.setTitle(truncateTitle(pattern.getTitle()));
        }
        // saveAndFlush so @CreationTimestamp (createdAt -> startedAt) is populated before mapping.
        AiConversationEntity saved = conversationRepository.saveAndFlush(conversation);
        if (context != null) {
            chatService.getObject().openingTurn(userId, saved.getId());
        }
        return mapper.toConversationResponse(saved);
    }

    /**
     * F7.5 (mezo-d20.8.5): the list label is user-editable — reversible, no history impact.
     * The 120 cap is the contract's (and the column's); validation runs at the boundary.
     */
    @Transactional
    public ConversationResponse rename(UUID userId, UUID conversationId, ConversationRenameRequest request) {
        AiConversationEntity conversation = getOwned(userId, conversationId);
        conversation.setTitle(request.getTitle());
        return mapper.toConversationResponse(conversationRepository.saveAndFlush(conversation));
    }

    /**
     * F7.5: soft delete via the entity's {@code @SQLDelete} — the thread (and through
     * {@link #getOwned}'s filter, its messages) becomes unreachable; nothing is purged.
     */
    @Transactional
    public void delete(UUID userId, UUID conversationId) {
        AiConversationEntity conversation = getOwned(userId, conversationId);
        if (conversation.isDaily()) {
            // mezo-r36n9.18: the Boop daily conversation is the day's record — it cannot be deleted
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("COMPANION_DAILY_CONVERSATION").build(), HttpStatus.CONFLICT);
        }
        // mezo-r36n9.313: the photos sent in it go with it (the bytes are the only heavy, private part)
        List<UUID> photos = messageRepository
                .findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(conversationId, userId).stream()
                .filter(m -> m.getPhotoIds() != null)
                .flatMap(m -> m.getPhotoIds().stream())
                .toList();
        imageStore.deleteAll(userId, photos);
        conversationRepository.delete(conversation);
    }

    public List<MessageResponse> listMessages(UUID userId, UUID conversationId) {
        getOwned(userId, conversationId);
        return messageRepository
                .findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(conversationId, userId)
                .stream()
                .map(mapper::toMessageResponse)
                .toList();
    }

    /** The title column (and the contract) cap at 120; a pattern title may be up to 200. */
    private static String truncateTitle(String title) {
        return title.length() <= 120 ? title : title.substring(0, 120);
    }

    /** Loads an owned conversation or throws 404 — shared with ChatService. */
    public AiConversationEntity getOwned(UUID userId, UUID conversationId) {
        return conversationRepository.findByIdAndCreatedByAndDeletedFalse(conversationId, userId)
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }
}
