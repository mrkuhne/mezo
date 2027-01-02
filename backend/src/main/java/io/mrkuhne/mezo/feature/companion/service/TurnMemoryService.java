package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.FactCandidateResponse;
import io.mrkuhne.mezo.api.dto.TurnMemoryResponse;
import io.mrkuhne.mezo.api.dto.TurnPersonFactResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ChatMemoryItem;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * S8 (mezo-d6ivw.12): the turn is the unit of visible memory. Composes what one chat turn did —
 * person facts through the people-owned {@link PersonFactService} port (ArchUnit companion →
 * people), owner-fact candidates by {@code derived_from_message_id}, and (Task 5) the forget
 * envelope on the message itself ({@code forgotten_memories}). Read-only; PEOPLE_SWITCH off ⇒ no person facts, never an error.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class TurnMemoryService {

    private final ConversationService conversationService;
    private final AiMessageRepository messageRepository;
    private final LearnedFactRepository learnedFactRepository;
    private final KnowledgeFactRepository knowledgeFactRepository;
    private final CompanionMapper mapper;
    private final ObjectProvider<PersonFactService> personFactService;
    private final AboutMeService aboutMeService;
    private final LearningPauseService learningPause;
    private final CandidateReplacement candidateReplacement;
    /** C2 (mezo-r36n9.485.23): the prompt block honours the one current-fact rule (switch {@code current-rule}). */
    private final CurrentFactRule currentFactRule;

    @Transactional(readOnly = true)
    public TurnMemoryResponse turnMemory(UUID userId, UUID conversationId, UUID messageId) {
        conversationService.getOwned(userId, conversationId);
        AiMessageEntity message = ownedUserMessage(userId, conversationId, messageId);
        // mezo-rrjxe: a turn made while learning was paused learned nothing - no chips, and the app says why
        if (learningPause.isPausedAt(userId, message.getCreatedAt())) {
            return TurnMemoryResponse.builder().forgetRequest(ForgetIntent.matches(message.getContent()))
                    .learningPaused(true).learned(List.of()).proposed(List.of()).forgotten(List.of()).build();
        }
        PersonFactService facts = personFactService.getIfAvailable();
        List<PersonFactEntity> personFacts = facts == null ? List.of()
                : facts.bySourceRefs(userId, PersonFactEntity.SOURCE_CHAT_TURN, List.of(message.getId().toString()));
        Map<UUID, String> names = facts == null ? Map.of()
                : facts.personNames(userId, personFacts.stream().map(PersonFactEntity::getPersonId).toList());
        // mezo-d6ivw.13: the „Rólam is" state of every chip — one batched read
        Map<UUID, UUID> aboutMe = aboutMeService.aboutMeFactIds(userId,
                personFacts.stream().map(PersonFactEntity::getId).toList());
        return TurnMemoryResponse.builder()
                .forgetRequest(ForgetIntent.matches(message.getContent()))
                .learned(personFacts.stream()
                        .map(f -> mapper.toTurnPersonFactResponse(f, names.getOrDefault(f.getPersonId(), ""),
                                aboutMe.get(f.getId())))
                        .toList())
                .letGo(letGo(userId, message.getId(), facts))
                .proposed(liveCandidates(userId, List.of(message.getId())).stream()
                        .map(c -> {
                            FactCandidateResponse r = mapper.toFactCandidateResponse(c);
                            r.setReplacesText(candidateReplacement.replacesText(userId, c));
                            r.setRelationLine(candidateReplacement.relationLine(userId, c));
                            r.setCanKeepBoth(candidateReplacement.canKeepBoth(userId, c) ? true : null);
                            return r;
                        }).toList())
                .forgotten(message.getForgottenMemories() == null ? List.of()
                        : message.getForgottenMemories().items().stream().map(mapper::toMemoryItemResponse).toList())
                .build();
    }

    /** mezo-r36n9.485.52: what this message made Atlas let go about a person; null (absent) when nothing. */
    private List<TurnPersonFactResponse> letGo(UUID userId, UUID messageId, PersonFactService facts) {
        List<PersonFactEntity> rows = facts == null ? List.of() : facts.letGoBy(userId, messageId.toString());
        if (rows.isEmpty()) {
            return null;
        }
        Map<UUID, String> names = facts.personNames(userId, rows.stream().map(PersonFactEntity::getPersonId).toList());
        return rows.stream()
                .map(f -> mapper.toTurnPersonFactResponse(f, names.getOrDefault(f.getPersonId(), ""), null)).toList();
    }

    /*
     * The reads below are deliberately NOT @Transactional (S8 final review): every caller already
     * runs inside a transaction (ChatForgetService, the chat turn), and the chat turn's
     * [Ebben a beszélgetésben] block must stay fail-open — a throw through a PARTICIPATING
     * transactional method would mark the turn rollback-only past ChatMemoryBlocks' catch
     * (the PeopleService#chatContextFor lesson). Reads join the caller's transaction.
     */

    /** The conversation's USER message ids, oldest first (an id-only query). */
    public List<UUID> userMessageIds(UUID userId, UUID conversationId) {
        return messageRepository.findUserMessageIds(conversationId, userId);
    }

    /** Every still-live memory item of the conversation — forget-all preview + [Ebben a beszélgetésben]. */
    public List<ChatMemoryItem> liveItems(UUID userId, UUID conversationId) {
        return liveItemsOf(userId, userMessageIds(userId, conversationId));
    }

    /**
     * C2: what the {@code [Ebben a beszélgetésben]} prompt block may call remembered. Like {@link #liveItems}, but a
     * decided candidate counts only while its knowledge fact is in the prompt and current (not superseded, ended,
     * muted), and it is listed with the fact's CURRENT text. The forget use keeps {@link #liveItems} — forgetting a
     * turn must still reach a superseded or muted fact learned from it.
     */
    public List<ChatMemoryItem> promptItems(UUID userId, UUID conversationId) {
        return itemsOf(userId, userMessageIds(userId, conversationId), true);
    }

    /** Live items of the given user messages, newest first: active chat person facts, undecided
     *  candidates (pending), accepted/refined candidates as their live knowledge fact. */
    public List<ChatMemoryItem> liveItemsOf(UUID userId, Collection<UUID> messageIds) {
        return itemsOf(userId, messageIds, false);
    }

    private List<ChatMemoryItem> itemsOf(UUID userId, Collection<UUID> messageIds, boolean forPrompt) {
        if (messageIds.isEmpty()) {
            return List.of();
        }
        List<ChatMemoryItem> items = new ArrayList<>();
        PersonFactService facts = personFactService.getIfAvailable();
        if (facts != null) {
            List<PersonFactEntity> rows = facts.bySourceRefs(userId, PersonFactEntity.SOURCE_CHAT_TURN,
                    messageIds.stream().map(UUID::toString).toList());
            Map<UUID, String> names = facts.personNames(userId, rows.stream().map(PersonFactEntity::getPersonId).toList());
            rows.forEach(f -> items.add(new ChatMemoryItem(ChatMemoryItem.KIND_PERSON_FACT, f.getId(), f.getPersonId(),
                    names.getOrDefault(f.getPersonId(), ""), f.getFactText(), f.getCreatedAt(), false,
                    UUID.fromString(f.getSourceRefId()))));
        }
        List<LearnedFactEntity> candidates = liveCandidates(userId, messageIds);
        Map<UUID, KnowledgeFactEntity> promptFacts = forPrompt ? promptFacts(userId, candidates) : Map.of();
        for (LearnedFactEntity c : candidates) {
            boolean pending = c.getUserDecision() == null;
            KnowledgeFactEntity fact = pending ? null : promptFacts.get(c.getPromotedFactId());
            if (forPrompt && !pending && fact == null) {
                continue; // superseded, ended, muted or out of the prompt: not "remembered" any more
            }
            items.add(new ChatMemoryItem(
                    pending ? ChatMemoryItem.KIND_FACT_CANDIDATE : ChatMemoryItem.KIND_KNOWLEDGE_FACT,
                    pending ? c.getId() : c.getPromotedFactId(), null, null,
                    fact != null ? fact.getFactText()
                            : c.getRefinedText() != null ? c.getRefinedText() : c.getCandidateText(),
                    c.getCreatedAt(), pending, c.getDerivedFromMessageId()));
        }
        items.sort(Comparator.comparing(ChatMemoryItem::createdAt).reversed());
        return items;
    }

    /** The promoted facts of the decided candidates that still belong in a prompt: in the prompt and current. */
    private Map<UUID, KnowledgeFactEntity> promptFacts(UUID userId, List<LearnedFactEntity> candidates) {
        List<UUID> promoted = candidates.stream().map(LearnedFactEntity::getPromotedFactId).filter(Objects::nonNull)
                .toList();
        if (promoted.isEmpty()) {
            return Map.of();
        }
        Map<UUID, KnowledgeFactEntity> facts = new java.util.HashMap<>();
        knowledgeFactRepository.findAllById(promoted).stream()
                .filter(f -> userId.equals(f.getCreatedBy()) && !f.isDeleted() && f.isIncludeInPrompt()
                        && currentFactRule.passes(f))
                .forEach(f -> facts.put(f.getId(), f));
        return facts;
    }

    /** Undecided candidates, plus accepted/refined ones whose promoted fact is still live. A
     *  rejected candidate (promotedFactId null) never shows again. */
    List<LearnedFactEntity> liveCandidates(UUID userId, Collection<UUID> messageIds) {
        if (messageIds.isEmpty()) {
            return List.of();
        }
        List<LearnedFactEntity> candidates = learnedFactRepository
                .findByCreatedByAndDerivedFromMessageIdInAndDeletedFalseOrderByCreatedAtAsc(userId, messageIds);
        List<UUID> promoted = candidates.stream().map(LearnedFactEntity::getPromotedFactId)
                .filter(Objects::nonNull).toList();
        Set<UUID> live = promoted.isEmpty() ? Set.of()
                : new HashSet<>(knowledgeFactRepository.findLiveIds(promoted, userId));
        return candidates.stream()
                .filter(c -> c.getUserDecision() == null
                        || (c.getPromotedFactId() != null && live.contains(c.getPromotedFactId())))
                .toList();
    }

    AiMessageEntity ownedUserMessage(UUID userId, UUID conversationId, UUID messageId) {
        return messageRepository.findByIdAndConversationIdAndCreatedByAndDeletedFalse(messageId, conversationId, userId)
                .filter(m -> AiMessageEntity.ROLE_USER.equals(m.getRole()))
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }
}
