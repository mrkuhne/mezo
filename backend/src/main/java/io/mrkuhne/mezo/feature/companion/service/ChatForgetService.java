package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ChatMemoryItem;
import io.mrkuhne.mezo.feature.companion.entity.ForgottenMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.people.service.MentionDetectionService;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * S8 (mezo-d6ivw.12, folds S6b mezo-d6ivw.9): "ezt ne jegyezd meg" in the chat. The chat and the
 * Tudástár speak the same verbs through the same writers: a person fact → {@link
 * PersonFactService#undo} (the inactive row is its own veto; its „Rólam is" copy goes too,
 * mezo-d6ivw.13); an undecided owner proposal → a
 * reject, which since S8 vetoes its text ({@link FactCandidateService#decide}); a proposal the
 * user already accepted in this conversation → {@link ForgetService#forgetFact}. Permanent — there
 * is no restore. The extraction race is closed by {@code extraction_blocked} (see {@link
 * MessageExtractionGate}): every row this service targets is marked BEFORE its items are read.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ChatForgetService {

    private final ConversationService conversationService;
    private final AiMessageRepository messageRepository;
    private final KnowledgeFactRepository knowledgeFactRepository;
    private final TurnMemoryService turnMemoryService;
    private final FactCandidateService factCandidateService;
    private final ForgetService forgetService;
    private final AboutMeService aboutMeService;
    private final ObjectProvider<PersonFactService> personFactService;
    private final ObjectProvider<MentionDetectionService> mentionDetectionService;
    private final AtlasMemoryProperties atlas;
    private final OwnerToday ownerToday;
    private final FactOwnerLock ownerLock;

    /** What the chat message asks of memory. Atlas 1.3: {@code forget-v2} off = the v1 Hungarian pre-screen,
     *  byte-identical; on = {@link ForgetIntent#classify} (English, quote guard, scope question). */
    public ForgetIntent.Verdict intent(String content) {
        if (atlas.forgetV2()) {
            return ForgetIntent.classify(content);
        }
        return ForgetIntent.matches(content) ? ForgetIntent.Verdict.FORGET_LATEST : ForgetIntent.Verdict.NONE;
    }

    /** Atlas 1.3 ({@code forget-v2}): the model's history drops forgotten turns. */
    public boolean hidesForgottenHistory() {
        return atlas.forgetV2();
    }

    /** Forgets what the IMMEDIATELY PRECEDING user message of the conversation learned (owner
     *  ruling 2026-09-28: never walks back to an older turn — "ezt" means the last thing said).
     *  Called by the chat turn BEFORE its own user row is persisted, so the newest user row read
     *  here is the one before the forget request. That row is marked no-extract first (its
     *  extraction may still be in flight), then its live items are read and forgotten. Empty list
     *  = that message learned nothing (the widen-to-conversation offer is handled by the caller). */
    @Transactional
    public List<ChatMemoryItem> forgetLatest(UUID userId, UUID conversationId) {
        List<UUID> rows = turnMemoryService.userMessageIds(userId, conversationId);
        if (rows.isEmpty()) {
            return List.of();
        }
        UUID preceding = rows.getLast();
        ownerLock.lock(userId); // before the row lock: an extraction takes the two in this order
        block(preceding);
        forgetMentions(userId, List.of(preceding));
        // read AFTER the row lock: an extraction that committed meanwhile is included
        Forgotten batch = new Forgotten();
        List<ChatMemoryItem> forgotten = forgetItems(userId, turnMemoryService.liveItemsOf(userId, List.of(preceding)), batch);
        announce(userId, List.of(preceding), batch);
        return forgotten;
    }

    /**
     * Atlas 1.3 ({@code forget-v2}): extraction found that this user message restates something the user made Boop
     * forget (the semantic relearn guard). The raw message leaves memory like a forgotten turn — blocked (no tool read,
     * no episode, no recall), its mentions forgotten, the propagation run — while candidates the same extraction judged
     * new stay proposed: only the restated part was forgotten. Joins the extraction's write transaction, which
     * also marks the turn's job written: a failure here rolls both back and the job runs again.
     */
    @Transactional
    public void forgetRelearned(UUID userId, UUID userMessageId) {
        if (!atlas.forgetV2()) {
            return;
        }
        block(userMessageId);
        forgetMentions(userId, List.of(userMessageId));
        announce(userId, List.of(userMessageId), new Forgotten());
    }

    /** What "Mindent ebből a beszélgetésből?" would forget — every still-live item. */
    @Transactional(readOnly = true)
    public List<ChatMemoryItem> preview(UUID userId, UUID conversationId) {
        conversationService.getOwned(userId, conversationId);
        return turnMemoryService.liveItems(userId, conversationId);
    }

    /** The widen step: forget every live item of every user message of the conversation, and
     *  append them to the triggering message's forget envelope (turn-memory shows them there).
     *  Atlas 1.3 (F04): {@code triggerMessageId} null = the drawer's "elfelejt + töröl", which has
     *  no triggering message — everything is forgotten the same way, and no message gets a copy. */
    @Transactional
    public List<ChatMemoryItem> forgetAll(UUID userId, UUID conversationId, UUID triggerMessageId) {
        conversationService.getOwned(userId, conversationId);
        AiMessageEntity trigger = triggerMessageId == null ? null
                : turnMemoryService.ownedUserMessage(userId, conversationId, triggerMessageId);
        ownerLock.lock(userId); // before the row locks: an extraction takes the two in this order
        List<UUID> rows = turnMemoryService.userMessageIds(userId, conversationId);
        rows.forEach(this::block);
        forgetMentions(userId, rows);
        Forgotten batch = new Forgotten();
        List<ChatMemoryItem> forgotten = forgetItems(userId, turnMemoryService.liveItemsOf(userId, rows), batch);
        announce(userId, rows, batch);
        if (trigger == null) {
            return forgotten;
        }
        AiMessageEntity fresh = messageRepository.findById(trigger.getId()).orElseThrow();
        fresh.setForgottenMemories(ForgottenMemoriesEnvelope.append(fresh.getForgottenMemories(), forgotten));
        fresh.setExtractionBlocked(true);
        messageRepository.saveAndFlush(fresh);
        return forgotten;
    }

    /** Atlas 1.3 ({@code forget-v2}): one propagation for the whole forget — the days of the forgotten messages (their
     *  summaries go stale) and the forgotten texts (their relearn guard). Off: nothing. */
    private void announce(UUID userId, List<UUID> userMessageIds, Forgotten batch) {
        if (!atlas.forgetV2()) {
            return;
        }
        java.time.ZoneId zone = ownerToday.zone();
        java.util.Set<java.time.LocalDate> days = new java.util.HashSet<>(batch.days);
        messageRepository.findAllById(userMessageIds).forEach(m -> {
            if (m.getCreatedAt() != null) {
                days.add(m.getCreatedAt().atZone(zone).toLocalDate());
            }
        });
        forgetService.announce(userId, days, batch.texts);
    }

    /** What one forget batch collected for its single propagation (Atlas memória review A6): the texts the veto rows are
     *  keyed on — a fact's CURRENT text, not the proposal's candidate wording — and the days of the source turns a
     *  forgotten fact blocked (A1). */
    private static final class Forgotten {
        final List<String> texts = new ArrayList<>();
        final java.util.Set<java.time.LocalDate> days = new java.util.HashSet<>();
    }

    private void block(UUID messageId) {
        messageRepository.findById(messageId).filter(m -> !m.isExtractionBlocked()).ifPresent(m -> {
            m.setExtractionBlocked(true);
            messageRepository.saveAndFlush(m); // the UPDATE takes the row lock the gate waits on
        });
    }

    /** mezo-tdabt: the people mentions written from the forgotten user messages go too (the daily
     *  summary and the person page quote their excerpts). Runs AFTER {@link #block}: a mention the
     *  async listener committed meanwhile is read here; one still in flight sees the block through
     *  the gate and is never written. Skipped when the people bean is absent. */
    private void forgetMentions(UUID userId, List<UUID> userMessageIds) {
        MentionDetectionService mentions = mentionDetectionService.getIfAvailable();
        if (mentions != null) {
            mentions.forgetBySourceRefs(userId, ChatMentionListener.SOURCE_REF_KIND, userMessageIds);
        }
        PersonFactService facts = personFactService.getIfAvailable();
        if (facts != null) {
            facts.closeLetGoFrom(userId, userMessageIds); // mezo-r36n9.485.52: no way back to what a forgotten message said
        }
    }

    private List<ChatMemoryItem> forgetItems(UUID userId, List<ChatMemoryItem> items, Forgotten batch) {
        PersonFactService facts = personFactService.getIfAvailable();
        List<ChatMemoryItem> done = new ArrayList<>();
        for (ChatMemoryItem item : items) {
            boolean forgotten = switch (item.kind()) {
                case ChatMemoryItem.KIND_PERSON_FACT -> {
                    if (facts == null) yield false;
                    forgetService.forgetPersonFactTexts(userId, item.refId(), item.text()); // forget-v2 only
                    facts.undo(userId, item.personId(), item.refId());
                    if (atlas.forgetV2()) {
                        // Atlas 1.3: a text veto too, so the relearn guard has a row to keep its vector on
                        forgetService.vetoFactText(userId, item.text());
                    }
                    // mezo-d6ivw.13: its „Rólam is" copy goes in the same transaction (the undo
                    // event's async listener would find nothing left — idempotent)
                    aboutMeService.remove(userId, item.refId());
                    yield true;
                }
                case ChatMemoryItem.KIND_FACT_CANDIDATE -> {
                    factCandidateService.decide(userId, item.refId(), FactDecisionRequest.builder()
                            .decision(FactDecisionRequest.DecisionEnum.REJECT).build());
                    forgetService.purgeProposals(userId, null, item.text()); // Atlas 1.3, forget-v2 only
                    yield true;
                }
                case ChatMemoryItem.KIND_KNOWLEDGE_FACT -> {
                    if (knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(item.refId(), userId).isEmpty()) {
                        yield false;
                    }
                    // A6: announce what was actually forgotten — the fact may have been edited since the proposal
                    batch.texts.add(forgetService.forgetFact(userId, item.refId(), false, batch.days));
                    yield true;
                }
                default -> false;
            };
            if (forgotten) {
                done.add(item);
                if (!ChatMemoryItem.KIND_KNOWLEDGE_FACT.equals(item.kind())) {
                    batch.texts.add(item.text()); // no promoted fact behind it: the candidate wording is the veto text
                }
            }
        }
        return done;
    }
}
