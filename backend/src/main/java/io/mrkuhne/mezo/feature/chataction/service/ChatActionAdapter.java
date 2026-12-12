package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionProperties;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionStatus;
import io.mrkuhne.mezo.feature.chataction.mapper.ChatActionMapper;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.feature.chataction.tools.ProposeTools;
import io.mrkuhne.mezo.feature.companion.port.ChatActionDraft;
import io.mrkuhne.mezo.feature.companion.port.ChatActionPort;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import java.time.Duration;
import java.time.Instant;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.support.ToolCallbacks;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Supplies the companion's {@link ChatActionPort}: the proposing tools and the stored cards. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class ChatActionAdapter implements ChatActionPort {

    private static final DateTimeFormatter CLOCK = DateTimeFormatter.ofPattern("HH:mm");
    /** How far back the prompt still hears about a card. */
    private static final Duration BLOCK_WINDOW = Duration.ofHours(36);

    private final ProposeTools proposeTools;
    private final ChatActionHandlers handlers;
    private final ChatActionRepository repository;
    private final ChatActionMapper mapper;
    private final ChatActionProperties properties;
    private final OwnerToday today;

    @Override
    public List<ToolCallback> tools() {
        return Arrays.stream(ToolCallbacks.from(proposeTools))
            .filter(cb -> handlers.enabled(cb.getToolDefinition().name().substring(TOOL_PREFIX.length())))
            .toList();
    }

    @Override
    @Transactional
    public List<ChatAction> store(UUID owner, UUID conversationId, UUID messageId, List<ChatActionDraft> drafts) {
        Instant now = today.now();
        Instant endOfDay = today.today().plusDays(1).atStartOfDay(today.zone()).toInstant();
        Instant earliest = now.plus(properties.minValidity());
        List<ChatActionEntity> cards = new ArrayList<>();
        for (ChatActionDraft draft : distinct(drafts)) {
            supersede(owner, conversationId, draft, now);
            ChatActionEntity e = new ChatActionEntity();
            e.setCreatedBy(owner);
            e.setConversationId(conversationId);
            e.setMessageId(messageId);
            e.setPosition((short) cards.size());
            e.setType(draft.type());
            e.setPayload(draft.payload());
            Duration own = handlers.require(draft.type()).validFor();
            e.setExpiresAt(own != null ? now.plus(own) : endOfDay.isAfter(earliest) ? endOfDay : earliest);
            e.setUpdatedAt(now);
            cards.add(e);
        }
        return repository.saveAllAndFlush(cards).stream().map(e -> mapper.toDto(e, now)).toList();
    }

    /** Within one turn the last draft of a slot wins, and the very same card is not shown twice. */
    private List<ChatActionDraft> distinct(List<ChatActionDraft> drafts) {
        Map<Object, ChatActionDraft> bySlot = new LinkedHashMap<>();
        for (ChatActionDraft d : drafts) {
            String slot = handlers.require(d.type()).slot(d.payload());
            bySlot.put(slot == null ? Map.entry(d.type(), d.payload()) : d.type() + "|" + slot, d);
        }
        return List.copyOf(bySlot.values());
    }

    private void supersede(UUID owner, UUID conversationId, ChatActionDraft draft, Instant now) {
        ChatActionHandler handler = handlers.require(draft.type());
        String slot = handler.slot(draft.payload());
        List<ChatActionEntity> open = repository.findByCreatedByAndConversationIdAndTypeAndStatusAndDeletedFalse(owner,
            conversationId, draft.type(), ChatActionStatus.PENDING.wire());
        // a correction of an adding card replaces ONE card: of the newest answer's, the one about the same thing, else
        // its last. The others stay, he may still mean them.
        UUID newest = open.stream().max(java.util.Comparator.comparing(ChatActionEntity::getCreatedAt))
            .map(ChatActionEntity::getMessageId).orElse(null);
        ChatActionEntity corrected = slot != null || !draft.correction() ? null : open.stream()
            .filter(e -> e.getMessageId().equals(newest))
            .max(java.util.Comparator.comparing((ChatActionEntity e) -> handler.sameThing(draft.payload(), e.getPayload()))
                .thenComparing(ChatActionEntity::getPosition)).orElse(null);
        open.stream()
            .filter(e -> slot != null ? slot.equals(handler.slot(e.getPayload())) : e == corrected)
            .forEach(e -> {
                e.setStatus(ChatActionStatus.SUPERSEDED.wire());
                e.setUpdatedAt(now);
                repository.save(e);
            });
    }

    @Override
    @Transactional(readOnly = true)
    public Map<UUID, List<ChatAction>> forMessages(UUID owner, Collection<UUID> messageIds) {
        if (messageIds.isEmpty()) {
            return Map.of();
        }
        Instant now = today.now();
        return repository.findByCreatedByAndMessageIdInAndDeletedFalseOrderByMessageIdAscPositionAsc(owner, messageIds)
            .stream().collect(Collectors.groupingBy(ChatActionEntity::getMessageId,
                Collectors.mapping(e -> mapper.toDto(e, now), Collectors.toList())));
    }

    @Override
    @Transactional(readOnly = true)
    public String contextBlock(UUID owner, UUID conversationId) {
        Instant now = today.now();
        String lines = repository
            .findTop12ByCreatedByAndConversationIdAndCreatedAtAfterAndDeletedFalseOrderByCreatedAtDescPositionDesc(
                owner, conversationId, now.minus(BLOCK_WINDOW))
            .reversed().stream()
            .filter(e -> handlers.enabled(e.getType()))
            .map(e -> line(e, now))
            .collect(Collectors.joining("\n"));
        return lines.isEmpty() ? "" : "\n[Kártyák ebben a beszélgetésben]\n" + lines + "\n";
    }

    private String line(ChatActionEntity e, Instant now) {
        String what = handlers.require(e.getType()).line(e.getPayload());
        return switch (ChatActionMapper.statusAt(e, now)) {
            case DONE -> DONE_MARKER + " " + CLOCK.format(e.getExecutedAt().atZone(today.zone())) + "-kor: " + what;
            case PENDING -> "- koppintásra vár, még nincs beírva: " + what;
            case UNDONE -> "- a felhasználó visszavonta: " + what;
            case DISMISSED -> "- a felhasználó félretette, nincs beírva: " + what;
            case SUPERSEDED -> "- újabb kártya váltotta fel: " + what;
            case EXPIRED -> "- lejárt, nincs beírva: " + what;
        };
    }
}
