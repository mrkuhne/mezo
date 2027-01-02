package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationForgetter;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryForgetVetoRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * S6 (mezo-d6ivw.6): the ONE place "Elfelejtem" happens. A forget is permanent — there is no
 * restore endpoint; the FE's ~5 s undo toast sends the request only when it expires.
 *
 * <p>A fact forget soft-deletes the row and vetoes its normalized text, so no text-minting writer
 * re-proposes it. A pattern-sourced fact is the same knowledge as its observation, so both go:
 * the pattern moves to {@code forgotten} (the publisher keeps it closed for good) and its id is
 * vetoed (promotion never re-mints it). Every consumer re-derives from the rows through the
 * already-wired events — graph archives the node, prompt channels simply stop seeing it.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ForgetService {

    private final KnowledgeFactRepository factRepository;
    private final PatternRepository patternRepository;
    private final MemoryForgetVetoRepository vetoRepository;
    private final LearnedFactRepository learnedFactRepository;
    /** Atlas memória review A1 ({@code forget-v2}): the chat turns a forgotten fact was learned from are blocked too. */
    private final AiMessageRepository messageRepository;
    private final OwnerToday ownerToday;
    private final ApplicationEventPublisher eventPublisher;
    private final AtlasMemoryProperties atlas;
    /** Review 2026-12-27, A1: the person memory, when the people feature is on. */
    private final org.springframework.beans.factory.ObjectProvider<io.mrkuhne.mezo.feature.people.service.PersonFactService> personFactService;
    private final org.springframework.beans.factory.ObjectProvider<io.mrkuhne.mezo.feature.people.service.MentionDetectionService> mentionDetectionService;
    /** Atlas 3.3: a forgotten fact takes its earlier wordings with it; a forgotten text is nobody's earlier wording. */
    private final io.mrkuhne.mezo.feature.companion.service.history.FactRevisions factRevisions;
    private final io.mrkuhne.mezo.feature.companion.repository.ContextManifestRepository contextManifests;
    private final io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService factHistory;
    /** mezo-r36n9.485.33 ({@code forget-v2}): the bell's stored messages quote the forgotten sentence too. */
    private final AppNotificationForgetter notifications;
    private final FactOwnerLock ownerLock;

    @Transactional
    public void forgetFact(UUID userId, UUID factId) {
        forgetFact(userId, factId, true);
    }

    /** {@code announce} false: the caller (the chat forget) publishes one {@link MemoryForgottenEvent} for the batch.
     *  Returns the forgotten text. */
    String forgetFact(UUID userId, UUID factId, boolean announce) {
        return forgetFact(userId, factId, announce, null);
    }

    /**
     * As {@link #forgetFact(UUID, UUID, boolean)}; {@code daysOut} (nullable) collects the days of the source chat turns
     * blocked by {@code forget-v2}, so a caller that announces the batch itself can hand them to the propagation.
     */
    String forgetFact(UUID userId, UUID factId, boolean announce, java.util.Set<java.time.LocalDate> daysOut) {
        ownerLock.lock(userId); // before the first read: an extraction holding this fact finishes first (see FactOwnerLock)
        KnowledgeFactEntity fact = factRepository.findByIdAndCreatedByAndDeletedFalse(factId, userId)
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        Optional<PatternEntity> source = sourcePattern(userId, fact);
        // BEFORE deleteAndVeto: purgeProposals soft-deletes the proposal rows this reads
        java.util.Set<java.time.LocalDate> sourceDays = new java.util.HashSet<>(blockSourceTurns(userId, fact.getId()));
        deleteAndVeto(userId, fact);
        sourceDays.addAll(forgetOrigin(userId, fact));
        source.ifPresent(pattern -> forgetPatternRow(userId, pattern));
        if (daysOut != null) {
            daysOut.addAll(sourceDays);
        }
        if (announce) {
            announce(userId, sourceDays, List.of(fact.getFactText()));
        }
        return fact.getFactText();
    }

    /**
     * Atlas memória review A1 ({@code forget-v2}): forgetting a fact leaves the chat turn it was learned from
     * recallable (history, tool reads, memory items, vectors). Every user message an accepted proposal of the fact was
     * derived from is marked {@code extraction_blocked} — the visibility rules then hide that turn and its reply.
     * Through JPA (a bulk UPDATE on a managed row is undone by a later flush). Returns those messages' days (owner
     * zone) for the propagation; empty when off or when the fact has no source message.
     */
    private java.util.Set<java.time.LocalDate> blockSourceTurns(UUID userId, UUID factId) {
        if (!atlas.forgetV2()) {
            return java.util.Set.of();
        }
        return blockTurns(userId, learnedFactRepository.findByCreatedByAndPromotedFactIdInAndDeletedFalse(userId, List.of(factId))
                .stream().map(LearnedFactEntity::getDerivedFromMessageId).toList());
    }

    /**
     * Review 2026-12-27, A1 (mezo-r36n9.485.47, {@code forget-v2}): a „Rólam is” copy says the person fact's own
     * sentence. Forgetting the copy forgets its origin too — as the chat forget does from the other side
     * ({@code ChatForgetService}): the person fact is retired (its inactive row is its own veto) and the chat turn it
     * was captured from is blocked. Without this the person block kept printing what he asked to forget. Taking the
     * fact off „Rólam is” ({@code AboutMeService#remove}) stays the mild way: copy gone, person fact kept. Returns the
     * blocked turn's days; off, no people memory, or the origin already gone: nothing.
     */
    private java.util.Set<java.time.LocalDate> forgetOrigin(UUID userId, KnowledgeFactEntity fact) {
        var people = personFactService.getIfAvailable();
        if (!atlas.forgetV2() || fact.getSourcePersonFactId() == null || people == null) {
            return java.util.Set.of();
        }
        var origin = people.ownedFact(userId, fact.getSourcePersonFactId()).orElse(null);
        if (origin == null) {
            return java.util.Set.of();
        }
        forgetNotifications(userId, List.of(origin.getId()), MemoryForgetVetoEntity.factTextVetoKey(origin.getFactText()));
        if (origin.isActive()) {
            people.undo(userId, origin.getPersonId(), origin.getId());
        }
        return blockOriginTurn(userId, origin);
    }

    /** The chat message a person fact was captured from is blocked; returns its day. No chat source: nothing. */
    private java.util.Set<java.time.LocalDate> blockOriginTurn(UUID userId,
            io.mrkuhne.mezo.feature.people.entity.PersonFactEntity origin) {
        if (!io.mrkuhne.mezo.feature.people.entity.PersonFactEntity.SOURCE_CHAT_TURN.equals(origin.getSourceRefKind())
                || origin.getSourceRefId() == null) {
            return java.util.Set.of();
        }
        try {
            return blockTurns(userId, List.of(UUID.fromString(origin.getSourceRefId())));
        } catch (IllegalArgumentException notAMessageId) {
            return java.util.Set.of();
        }
    }

    /** Blocks the owner's own chat messages among {@code candidateIds} (nulls allowed); see {@link #blockSourceTurns}. */
    private java.util.Set<java.time.LocalDate> blockTurns(UUID userId, List<UUID> candidateIds) {
        if (!atlas.forgetV2()) {
            return java.util.Set.of();
        }
        List<UUID> messageIds = candidateIds.stream().filter(java.util.Objects::nonNull).distinct().toList();
        java.util.Set<java.time.LocalDate> days = new java.util.HashSet<>();
        List<UUID> owned = new java.util.ArrayList<>();
        for (var message : messageRepository.findAllById(messageIds)) {
            if (!userId.equals(message.getCreatedBy()) || !AiMessageEntity.ROLE_USER.equals(message.getRole())) {
                continue;
            }
            if (!message.isExtractionBlocked()) {
                message.setExtractionBlocked(true);
                messageRepository.saveAndFlush(message); // the UPDATE takes the row lock an in-flight extraction waits on
            }
            if (message.getCreatedAt() != null) {
                days.add(message.getCreatedAt().atZone(ownerToday.zone()).toLocalDate());
            }
            owned.add(message.getId());
        }
        // the people mentions of those turns go too (as in the chat forget): the day summary this forget re-writes
        // and the person page quote their excerpts, which are slices of the forgotten message
        var mentions = mentionDetectionService.getIfAvailable();
        if (mentions != null && !owned.isEmpty()) {
            mentions.forgetBySourceRefs(userId, ChatMentionListener.SOURCE_REF_KIND, owned);
        }
        var people = personFactService.getIfAvailable();
        if (people != null) {
            people.closeLetGoFrom(userId, owned); // mezo-r36n9.485.52: no way back to what a forgotten message said
        }
        return days;
    }

    /**
     * Atlas 1.3 ({@code forget-v2}): the proposals that taught a forgotten text go with it — the one promoted to
     * {@code factId} (may be null) and every proposal with the same veto key, whatever its decision — so neither a
     * tool read nor the Tudás history shows the forgotten sentence again. Off: nothing.
     */
    void purgeProposals(UUID userId, UUID factId, String text) {
        clearPreviousText(userId, factId);
        if (!atlas.forgetV2() || text == null) {
            return;
        }
        // through JPA, not a bulk UPDATE: a candidate decided in this same transaction is a managed entity, and a
        // later flush of it must not write is_deleted back to false
        String key = MemoryForgetVetoEntity.factTextVetoKey(text);
        List<UUID> gone = new java.util.ArrayList<>();
        if (factId != null) {
            gone.add(factId);
        }
        learnedFactRepository.findByCreatedByAndDeletedFalse(userId).stream()
                .filter(c -> (factId != null && (factId.equals(c.getPromotedFactId())
                                // Atlas 2.2: a CORRECT/REFINE/ARCHIVE on it — but not an accepted proposal that
                                // became ANOTHER, live fact (a confirmation shown with this fact as its relation)
                                || (factId.equals(c.getTargetFactId()) && c.getPromotedFactId() == null)))
                        || key.equals(MemoryForgetVetoEntity.factTextVetoKey(c.getCandidateText()))
                        || (c.getRefinedText() != null
                            && key.equals(MemoryForgetVetoEntity.factTextVetoKey(c.getRefinedText()))))
                .forEach(c -> {
                    gone.add(c.getId());
                    learnedFactRepository.delete(c); // @SQLDelete → soft delete
                });
        forgetNotifications(userId, gone, key);
    }

    /**
     * mezo-r36n9.485.40 review ({@code forget-v2}): a person fact forgotten in the chat. Its „Rólam is” copies go through
     * {@code AboutMeService#remove}, which is also the mild "take it off" and so cleans nothing — here the bell, the
     * weekly review, the earlier wordings and the proposals of each copy lose the sentence. The copy may carry the
     * person's name in front, so it is matched by its own id and text. Call before the copies are removed.
     */
    void forgetPersonFactTexts(UUID userId, UUID personFactId, String shownText) {
        if (!atlas.forgetV2()) {
            return;
        }
        forgetNotifications(userId, List.of(personFactId), MemoryForgetVetoEntity.factTextVetoKey(shownText));
        var people = personFactService.getIfAvailable();
        if (people != null) {
            people.ownedFact(userId, personFactId).ifPresent(origin -> forgetNotifications(userId,
                    List.of(personFactId), MemoryForgetVetoEntity.factTextVetoKey(origin.getFactText())));
        }
        for (KnowledgeFactEntity copy : factRepository
                .findByCreatedByAndSourcePersonFactIdInAndDeletedFalse(userId, List.of(personFactId))) {
            factRevisions.forgetOfFact(userId, copy.getId());
            contextManifests.forgetFact(userId, copy.getId());
            purgeProposals(userId, copy.getId(), copy.getFactText());
        }
    }

    /** mezo-r36n9.485.33 ({@code forget-v2}): the bell's messages about the forgotten rows, or quoting the text. */
    private void forgetNotifications(UUID userId, List<UUID> refIds, String textKey) {
        if (!atlas.forgetV2()) {
            return;
        }
        notifications.forgetRefs(userId, refIds);
        if (textKey != null) {
            notifications.forgetQuoted(userId, textKey, MemoryForgetVetoEntity::factTextVetoKey);
        }
        eventPublisher.publishEvent(new ForgottenTextEvent(userId, refIds, textKey));
    }

    /**
     * Atlas 2.2: a correction or refinement keeps the fact's old wording on its proposal row ({@code previous_text}).
     * Forgetting the fact forgets that wording too — whatever the {@code forget-v2} switch says, since only the 2.2
     * engine writes the column and a forgotten sentence must not outlive the forget in a history field.
     */
    private void clearPreviousText(UUID userId, UUID factId) {
        if (factId == null) {
            return;
        }
        learnedFactRepository.findByCreatedByAndDeletedFalse(userId).stream()
                .filter(c -> factId.equals(c.getTargetFactId()) && c.getPreviousText() != null)
                .forEach(c -> {
                    c.setPreviousText(null);
                    learnedFactRepository.save(c);
                });
    }

    /** Atlas 1.3 ({@code forget-v2}): hands the forget to {@link ForgetPropagationListener} after commit. Off: nothing. */
    void announce(UUID userId, List<String> vetoTexts) {
        announce(userId, java.util.Set.of(), vetoTexts);
    }

    void announce(UUID userId, java.util.Set<java.time.LocalDate> days, List<String> vetoTexts) {
        if (atlas.forgetV2()) {
            eventPublisher.publishEvent(new MemoryForgottenEvent(userId, days, vetoTexts));
        }
    }

    /** "Elfelejtem" on an observation row: its learned fact (if any) goes with its text vetoed,
     *  and the row itself becomes {@code forgotten} + pattern-vetoed, so it is never shown or
     *  promoted again. Only reflection-owned rows are the user's to forget — statistical rows
     *  are recomputed nightly and have no Tudástár presence. */
    @Transactional
    public void forgetObservation(UUID userId, UUID patternId) {
        ownerLock.lock(userId);
        PatternEntity pattern = patternRepository.findByIdAndCreatedByAndDeletedFalse(patternId, userId)
                .filter(PatternEntity::isReflectionOwned)
                .filter(p -> !p.isForgotten())
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("COMPANION_PATTERN_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        List<String> texts = new java.util.ArrayList<>();
        if (pattern.getPromotedFactId() != null) {
            factRepository.findByIdAndCreatedByAndDeletedFalse(pattern.getPromotedFactId(), userId)
                    .ifPresent(fact -> {
                        deleteAndVeto(userId, fact);
                        texts.add(fact.getFactText());
                    });
        }
        forgetPatternRow(userId, pattern);
        announce(userId, texts);
    }

    /** S8 (mezo-d6ivw.12): a rejected proposal is never proposed again — the SAME fact_text veto a
     *  forget writes, through the one shared key helper (lesson 41). Idempotent. */
    @Transactional
    public void vetoFactText(UUID userId, String text) {
        veto(userId, MemoryForgetVetoEntity.DOMAIN_FACT_TEXT, MemoryForgetVetoEntity.factTextVetoKey(text));
    }

    /**
     * Atlas 3.3 residual (mezo-r36n9.485.32): forgets ONE earlier wording of a living fact — the fact itself, its present
     * wording and its other earlier versions stay. {@code text} must be on the fact's history (switch
     * {@code change-history}); otherwise 404.
     *
     * <p>What goes: every stored revision with that wording, every replaced or merged fact row that says it (its own
     * successor takes over its place in the chain and its other earlier wordings), the proposals that taught it or kept
     * it as {@code previous_text}, and the chat turns those came from ({@code forget-v2}: blocked from recall).
     *
     * <p>The wording is vetoed by its EXACT text only: no veto vector is made. An earlier wording is nearly the same
     * sentence as the present one („napi 3 kávé" / „napi 2 kávé"), so the paraphrase guard would take the living fact
     * for a forgotten one — its restatements would stop reinforcing it and block their own turns.
     */
    @Transactional
    public void forgetEarlierWording(UUID userId, UUID factId, String text) {
        ownerLock.lock(userId);
        KnowledgeFactEntity fact = factRepository.findByIdAndCreatedByAndDeletedFalse(factId, userId)
                .orElseThrow(ForgetService::notFound);
        String key = MemoryForgetVetoEntity.factTextVetoKey(text);
        if (factHistory.historyOf(userId, fact).earlier().stream()
                .noneMatch(v -> key.equals(MemoryForgetVetoEntity.factTextVetoKey(v.text())))) {
            throw notFound();
        }
        java.util.Set<java.time.LocalDate> days = forgetWordingProposals(userId, key);
        for (KnowledgeFactEntity old : factRepository
                .findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId)) {
            if (old.getSupersededBy() != null && isReplaced(old)
                    && key.equals(MemoryForgetVetoEntity.factTextVetoKey(old.getFactText()))) {
                days.addAll(forgetReplacedRow(userId, old));
            }
        }
        // the observation the living fact came from, when it still says the forgotten wording: only the observation goes
        // (left confirmed it would keep speaking through the graph and the record reads); the fact stays
        sourcePattern(userId, fact)
                .filter(p -> !p.isForgotten())
                .filter(p -> says(key, p.getTitle())
                        || says(key, FactTextComposer.compose(p.getKind(), p.getTitle(), p.getMechanism())))
                .ifPresent(p -> forgetPatternRow(userId, p));
        veto(userId, MemoryForgetVetoEntity.DOMAIN_FACT_TEXT, key); // also deletes the revisions with this wording
        announce(userId, days, List.of()); // no text: see the exact-text rule above
    }

    private static SystemRuntimeErrorException notFound() {
        return new SystemRuntimeErrorException(SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
    }

    private static boolean isReplaced(KnowledgeFactEntity fact) {
        return KnowledgeFactEntity.MUTED_SUPERSEDED.equals(fact.getMutedReason())
                || KnowledgeFactEntity.MUTED_MERGED.equals(fact.getMutedReason());
    }

    /**
     * A replaced row whose wording is forgotten. Unlike {@link #deleteAndVeto} nothing it had replaced is released (those
     * are still earlier versions of the living fact): its predecessors and its other earlier wordings pass to its
     * successor. Its observation goes with it unless that has since promoted another fact.
     */
    private java.util.Set<java.time.LocalDate> forgetReplacedRow(UUID userId, KnowledgeFactEntity old) {
        java.util.Set<java.time.LocalDate> days = new java.util.HashSet<>(blockSourceTurns(userId, old.getId()));
        // the turn that replaced it („már nem X, hanem Y") quoted the wording too
        days.addAll(blockTurns(userId, learnedFactRepository.findByCreatedByAndDeletedFalse(userId).stream()
                .filter(c -> c.getPromotedFactId() != null && (old.getId().equals(c.getReplacesFactId())
                        // mezo-r36n9.485.25: a confirmed contradiction names it as its target, or took over its successor
                        || (MemoryAction.REQUEST_CONFIRMATION.name().equals(c.getDecision())
                                && (old.getId().equals(c.getTargetFactId())
                                        || c.getPromotedFactId().equals(old.getSupersededBy())))))
                .map(LearnedFactEntity::getDerivedFromMessageId).toList()));
        for (KnowledgeFactEntity before : factRepository.findByCreatedByAndSupersededByAndDeletedFalse(userId, old.getId())) {
            before.setSupersededBy(old.getSupersededBy());
            if (KnowledgeFactEntity.MUTED_MERGED.equals(before.getMutedReason())
                    && !KnowledgeFactEntity.MUTED_MERGED.equals(old.getMutedReason())) {
                // the new successor replaced the row this one was folded into; it never absorbed this one
                before.mute(KnowledgeFactEntity.MUTED_SUPERSEDED, before.getMutedAt());
            }
            factRepository.save(before);
        }
        factRevisions.passTo(userId, old.getId(), old.getSupersededBy());
        sourcePattern(userId, old)
                .filter(p -> p.getPromotedFactId() == null || old.getId().equals(p.getPromotedFactId()))
                .ifPresent(p -> forgetPatternRow(userId, p));
        withdrawMergeProposals(userId, old.getId());
        purgeProposals(userId, old.getId(), old.getFactText());
        factRepository.delete(old); // @SQLDelete → soft delete
        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, old.getId()));
        return days;
    }

    /**
     * The proposals of a forgotten wording: one that said it is deleted, one that only kept it as the wording it changed
     * loses that field. The turns of both quoted the wording, so both are blocked; returns their days.
     */
    private java.util.Set<java.time.LocalDate> forgetWordingProposals(UUID userId, String key) {
        List<UUID> messageIds = new java.util.ArrayList<>();
        List<UUID> gone = new java.util.ArrayList<>();
        for (LearnedFactEntity c : learnedFactRepository.findByCreatedByAndDeletedFalse(userId)) {
            boolean says = says(key, c.getCandidateText()) || says(key, c.getRefinedText());
            boolean changedIt = says(key, c.getPreviousText());
            if (!says && !changedIt) {
                continue;
            }
            messageIds.add(c.getDerivedFromMessageId());
            if (changedIt) {
                c.setPreviousText(null);
                learnedFactRepository.save(c);
            }
            if (says) {
                gone.add(c.getId());
                learnedFactRepository.delete(c); // @SQLDelete → soft delete
            }
        }
        forgetNotifications(userId, gone, key);
        return new java.util.HashSet<>(blockTurns(userId, messageIds));
    }

    /**
     * mezo-r36n9.485.24: he explicitly asked to remember something he once made Atlas forget — these forgotten texts are
     * no longer refused. What the forget took away stays gone; only the new sentence is learned. Joins the write that
     * learns it, so a failed write keeps the refusal. Returns how many refusals were lifted.
     */
    @Transactional
    public int liftVetoes(UUID userId, java.util.Collection<String> vetoKeys) {
        if (!atlas.forgetCompleteActive() || vetoKeys.isEmpty()) {
            return 0;
        }
        List<MemoryForgetVetoEntity> lifted = vetoRepository.findByCreatedByAndDomainAndVetoKeyInAndDeletedFalse(userId,
                MemoryForgetVetoEntity.DOMAIN_FACT_TEXT, vetoKeys);
        vetoRepository.deleteAll(lifted); // @SQLDelete → soft delete
        vetoRepository.flush();
        return lifted.size();
    }

    /**
     * mezo-r36n9.485.24: earlier turns whose message or answer restates something forgotten ({@link RestatingTurns}) are
     * forgotten like the turn a fact was learned from.
     */
    @Transactional
    public void forgetRestatingTurns(UUID userId, List<UUID> userMessageIds) {
        if (!atlas.forgetCompleteActive() || userMessageIds.isEmpty()) {
            return;
        }
        ownerLock.lock(userId); // before the row locks: an extraction takes the two in this order
        blockTurns(userId, userMessageIds);
    }

    /**
     * mezo-r36n9.485.24: he took a person fact back on the person's page. As in the chat forget, the message it was
     * captured from is hidden, the bell and its „Rólam is” copies lose the sentence and the day's summary is rewritten.
     * The text is refused word for word only, WITHOUT a paraphrase vector: an undo often means „this is wrong”, a
     * correction sits as close as a rewording, and the person guard would drop it silently (it has no „ask him”).
     * Joins the undo's transaction. Off: the undo alone, as before.
     */
    @Transactional
    public void forgetUndonePersonFact(UUID userId, UUID personFactId) {
        var people = personFactService.getIfAvailable();
        if (!atlas.forgetCompleteActive() || people == null) {
            return;
        }
        ownerLock.lock(userId); // before the person fact's own row lock, as the chat forget takes them
        var origin = people.ownedFact(userId, personFactId).orElse(null);
        if (origin == null) {
            return;
        }
        List<String> texts = new java.util.ArrayList<>(List.of(origin.getFactText()));
        factRepository.findByCreatedByAndSourcePersonFactIdInAndDeletedFalse(userId, List.of(personFactId))
                .forEach(copy -> texts.add(copy.getFactText()));
        forgetPersonFactTexts(userId, personFactId, origin.getFactText());
        texts.forEach(text -> vetoFactText(userId, text));
        announce(userId, blockOriginTurn(userId, origin), List.of()); // no text: no paraphrase vector, see above
    }

    private static boolean says(String key, String text) {
        return text != null && key.equals(MemoryForgetVetoEntity.factTextVetoKey(text));
    }

    private Optional<PatternEntity> sourcePattern(UUID userId, KnowledgeFactEntity fact) {
        UUID viaEnvelope = fact.getProvenance() == null ? null : fact.getProvenance().patternId();
        if (viaEnvelope != null) {
            Optional<PatternEntity> row = patternRepository.findByIdAndCreatedByAndDeletedFalse(viaEnvelope, userId);
            if (row.isPresent()) return row;
        }
        // pre-S2 promotions carry no envelope — the loose back-reference still finds them
        return patternRepository.findByCreatedByAndPromotedFactIdIsNotNullAndDeletedFalse(userId).stream()
                .filter(p -> fact.getId().equals(p.getPromotedFactId()))
                .findFirst();
    }

    void deleteAndVeto(UUID userId, KnowledgeFactEntity fact) {
        veto(userId, MemoryForgetVetoEntity.DOMAIN_FACT_TEXT, MemoryForgetVetoEntity.factTextVetoKey(fact.getFactText()));
        factRepository.delete(fact); // @SQLDelete → soft delete
        factRevisions.forgetOfFact(userId, fact.getId()); // Atlas 3.3: hard delete, whatever the switches say
        contextManifests.forgetFact(userId, fact.getId()); // Atlas 4.1: its id leaves the answers' manifests too
        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, fact.getId()));
        releaseSuperseded(userId, fact.getId());
        withdrawMergeProposals(userId, fact.getId());
        purgeProposals(userId, fact.getId(), fact.getFactText());
    }

    /** S9 final-review I2b (mezo-d6ivw.10): a pending merge proposal that would fold the
     *  forgotten fact back in is withdrawn (soft-deleted) — accepting it later must never
     *  resurrect a forgotten sentence. Decided proposals are history and stay as they are. */
    private void withdrawMergeProposals(UUID userId, UUID forgottenId) {
        learnedFactRepository.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(userId).stream()
                .filter(c -> LearnedFactEntity.SOURCE_MERGE.equals(c.getSource()))
                .filter(c -> c.getMergeMemberIds() != null && c.getMergeMemberIds().contains(forgottenId))
                .forEach(learnedFactRepository::delete); // @SQLDelete → soft delete
    }

    /**
     * A drift supersession's successor is gone, so "felülírta egy újabb észrevétel" is no longer
     * true of the original (S9: nor "összevontam" of a merged-away loser). It is not re-injected on its own (the user made the knowledge go
     * away, not come back) — it becomes the user's own mute: silent, listed under
     * Elhallgattatott, one tap from Visszakapcsolom.
     */
    private void releaseSuperseded(UUID userId, UUID forgottenId) {
        Instant now = Instant.now();
        for (KnowledgeFactEntity original : factRepository.findByCreatedByAndSupersededByAndDeletedFalse(userId, forgottenId)) {
            // S9 final-review I4: a merged-away loser whose survivor is forgotten is released the
            // same way — "összevontam" is no longer true of it either.
            // Atlas 1.2: the supersession's validity end goes with its link (before the reason changes)
            original.releaseSuccessor();
            if (KnowledgeFactEntity.MUTED_SUPERSEDED.equals(original.getMutedReason())
                    || KnowledgeFactEntity.MUTED_MERGED.equals(original.getMutedReason())) {
                original.mute(KnowledgeFactEntity.MUTED_USER, now);
            }
            factRepository.save(original);
            eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, original.getId()));
        }
    }

    void forgetPatternRow(UUID userId, PatternEntity pattern) {
        veto(userId, MemoryForgetVetoEntity.DOMAIN_PATTERN, pattern.getId().toString());
        pattern.setStatus(PatternEntity.STATUS_FORGOTTEN);
        patternRepository.save(pattern);
        List<UUID> gone = new java.util.ArrayList<>(List.of(pattern.getId()));
        // an open drift card about a forgotten claim must not ask about it any more
        patternRepository.findByCreatedByAndKindAndPairKeyAndDeletedFalse(userId, PatternEntity.KIND_REFLECTION,
                        PatternEntity.PAIR_KEY_DRIFT_PREFIX + pattern.getId())
                .filter(drift -> !drift.isUserFrozen())
                .ifPresent(drift -> {
                    drift.setStatus(PatternEntity.STATUS_FORGOTTEN);
                    patternRepository.save(drift);
                    gone.add(drift.getId());
                });
        forgetNotifications(userId, gone, null);
        eventPublisher.publishEvent(new PatternRetractedEvent(userId, pattern.getId()));
    }

    private void veto(UUID userId, String domain, String key) {
        if (MemoryForgetVetoEntity.DOMAIN_FACT_TEXT.equals(domain)) {
            factRevisions.forgetText(userId, key); // Atlas 3.3: also when the veto row already exists (idempotent)
        }
        if (vetoRepository.existsByCreatedByAndDomainAndVetoKeyAndDeletedFalse(userId, domain, key)) return;
        MemoryForgetVetoEntity veto = new MemoryForgetVetoEntity();
        veto.setCreatedBy(userId);
        veto.setDomain(domain);
        veto.setVetoKey(key);
        vetoRepository.save(veto);
    }
}
