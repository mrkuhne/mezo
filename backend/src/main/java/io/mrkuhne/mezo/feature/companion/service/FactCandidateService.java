package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.FactCandidateResponse;
import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.entity.FactMergeLedgerEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.FactMergeLedgerRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/**
 * The V1.2 pending inbox + the accept/refine/reject decision. Confirm is an explicit L2 action
 * (IDENT-6) — accept/refine promote the candidate into a {@code knowledge_fact} whose source is
 * INHERITED from the candidate (chat extraction ⇒ 'chat', weekly review ⇒ 'weekly_review'),
 * which the V1.1 top-N injection then carries into every prompt. One decision per candidate.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FactCandidateService {

    /** The request's „Mindkettő igaz”; stored as an accept. */
    private static final String DECISION_KEEP_BOTH = "keep_both";

    private final LearnedFactRepository learnedFactRepository;
    private final KnowledgeFactRepository knowledgeFactRepository;
    private final AiMessageRepository messageRepository;
    private final CompanionMapper mapper;
    private final ApplicationEventPublisher eventPublisher;
    private final ForgetService forgetService;
    private final AtlasMemoryProperties atlas;
    private final OwnerToday ownerToday;
    private final FactSupersession factSupersession;
    private final CandidateReplacement candidateReplacement;
    private final FactMergeLedgerRepository mergeLedgerRepository;
    private final FactOwnerLock ownerLock;
    /** Atlas 3.3: keeps the wording a CORRECT / REFINE rewrites. */
    private final io.mrkuhne.mezo.feature.companion.service.history.FactRevisions factRevisions;

    public List<FactCandidateResponse> listPending(UUID userId) {
        return learnedFactRepository
                .findPendingVisible(userId, Instant.now())
                .stream()
                .map(candidate -> toResponse(userId, candidate))
                // S9 final-review I2b: a merge proposal with fewer than two members left is no
                // longer a merge (a member was forgotten or deleted since) — it is not offered.
                .filter(response -> !LearnedFactEntity.SOURCE_MERGE.equals(response.getSource())
                        || response.getMergeSources() == null || response.getMergeSources().size() >= 2)
                .toList();
    }

    @Transactional
    public FactCandidateResponse decide(UUID userId, UUID candidateId, FactDecisionRequest request) {
        ownerLock.lock(userId); // before the read: a second tap waits here and then finds the decision made
        LearnedFactEntity candidate = getOwned(userId, candidateId);
        if (candidate.getUserDecision() != null) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("COMPANION_CANDIDATE_ALREADY_DECIDED").build());
        }
        String decision = request.getDecision().getValue();
        if (LearnedFactEntity.DECISION_SNOOZE.equals(decision)) {
            // „Most ne” (U9b): not a decision — the candidate stays open and returns in 14 days.
            // S9 final-review I3: a merge proposal's „Később” returns at the NEXT Monday sweep.
            Instant now = Instant.now();
            candidate.setSnoozedUntil(LearnedFactEntity.SOURCE_MERGE.equals(candidate.getSource())
                    ? CandidateSnooze.nextMergeSweep(now)
                    : now.plus(CandidateSnooze.DURATION));
            return toResponse(userId, learnedFactRepository.saveAndFlush(candidate));
        }
        boolean isMerge = LearnedFactEntity.SOURCE_MERGE.equals(candidate.getSource());
        switch (decision) {
            case LearnedFactEntity.DECISION_ACCEPT ->
                    candidate.setPromotedFactId(promoteDecision(userId, candidate.getCandidateText(), candidate));
            case LearnedFactEntity.DECISION_REFINE -> {
                if (request.getRefinedText() == null || request.getRefinedText().isBlank()) {
                    throw new SystemRuntimeErrorException(
                            SystemMessage.field("VALIDATION_REQUIRED_FIELD", "refinedText").build());
                }
                candidate.setRefinedText(request.getRefinedText());
                candidate.setPromotedFactId(promoteDecision(userId, request.getRefinedText(), candidate));
            }
            case DECISION_KEEP_BOTH -> {
                candidate.setPromotedFactId(keepBoth(userId, candidate));
                decision = LearnedFactEntity.DECISION_ACCEPT; // the row says what happened to the sentence: accepted
            }
            // S8 (mezo-d6ivw.12): "Ne" is permanent — chat chip AND inbox. The extractor's veto
            // check (FactExtractionService) then never re-proposes the same text. S9: a merge
            // proposal's „Maradjon külön" is not a forget — the member facts stand exactly as
            // they were, so no veto row and the members are left untouched.
            case LearnedFactEntity.DECISION_REJECT -> {
                if (!isMerge) {
                    forgetService.vetoFactText(userId, candidate.getCandidateText());
                }
            }
            default -> throw new SystemRuntimeErrorException(
                    SystemMessage.field("VALIDATION_INVALID_VALUE", "decision").build());
        }
        candidate.setUserDecision(decision);
        if (candidate.getPromotedFactId() != null) {
            // W2.2 (mezo-b3pp.7): accept/refine just minted (or re-confirmed) a knowledge_fact —
            // promote it into a PREFERENCE node. Reject never sets promotedFactId, so no event fires.
            eventPublisher.publishEvent(new KnowledgeFactPromotedEvent(userId, candidate.getPromotedFactId()));
        }
        return toResponse(userId, learnedFactRepository.saveAndFlush(candidate));
    }

    /**
     * mezo-r36n9.485.25, „Mindkettő igaz”: the sentence becomes a fact and the one it named stays current. The proposal
     * lets go of it (nothing may replace it later), and the pair is remembered as his decision, so the weekly merge never
     * offers to join the two.
     */
    private UUID keepBoth(UUID userId, LearnedFactEntity candidate) {
        if (!MemoryAction.REQUEST_CONFIRMATION.name().equals(candidate.getDecision())) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.field("VALIDATION_INVALID_VALUE", "decision").build());
        }
        UUID other = candidate.getTargetFactId();
        candidate.setTargetFactId(null);
        UUID factId = promoteDecision(userId, candidate.getCandidateText(), candidate);
        if (other != null) {
            FactMergeLedgerEntity apart = new FactMergeLedgerEntity();
            apart.setCreatedBy(userId);
            apart.setMemberKey(FactMergeLedgerEntity.keyOf(List.of(factId, other)));
            apart.setKind(FactMergeLedgerEntity.KIND_PROPOSAL);
            mergeLedgerRepository.save(apart);
        }
        return factId;
    }

    /**
     * Atlas 2.3 (mezo-r36n9.485.7): the code accepts a NEW chat candidate itself — the risk policy ({@code auto}) or the
     * owner's „jegyezd meg” ({@code remember}). Promotes it exactly as the owner's accept would, stamps the fact with
     * when and why (the chat chip and the Tudás source chip show it, „Visszavonom” / „Felejtsd el” forget it with a
     * tombstone), and marks the candidate {@code auto} so it never waits in the inbox. Joins the caller's write
     * transaction (the extraction's, next to its S8 gate and job mark). Returns the fact.
     */
    @Transactional
    public UUID autoAccept(UUID userId, LearnedFactEntity candidate, String kind) {
        if (candidate.getUserDecision() != null) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("COMPANION_CANDIDATE_ALREADY_DECIDED").build());
        }
        UUID factId = promoteDecision(userId, candidate.getCandidateText(), candidate);
        if (factId != null) {
            knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(factId, userId).ifPresent(fact -> {
                fact.setAutoLearnedAt(Instant.now());
                fact.setAutoLearnedKind(kind);
                knowledgeFactRepository.save(fact);
            });
        }
        candidate.setPromotedFactId(factId);
        candidate.setUserDecision(LearnedFactEntity.DECISION_AUTO);
        learnedFactRepository.saveAndFlush(candidate);
        if (factId != null) {
            eventPublisher.publishEvent(new KnowledgeFactPromotedEvent(userId, factId));
        }
        return factId;
    }

    /** S9 (mezo-d6ivw.10): a merge candidate's {@code mergeSources} are the member facts' CURRENT
     *  texts, resolved live (never cached on the candidate) — owner-checked, order preserved by
     *  {@code mergeMemberIds}, a member the owner since deleted is simply skipped. */
    private FactCandidateResponse toResponse(UUID userId, LearnedFactEntity candidate) {
        if (!LearnedFactEntity.SOURCE_MERGE.equals(candidate.getSource()) || candidate.getMergeMemberIds() == null) {
            FactCandidateResponse response = mapper.toFactCandidateResponse(candidate);
            if (response.getEvidence() == null) {
                response.setEvidence(hisWords(userId, candidate));
            }
            response.setReplacesText(candidateReplacement.replacesText(userId, candidate));
            response.setRelationLine(candidateReplacement.relationLine(userId, candidate));
            response.setCanKeepBoth(candidateReplacement.canKeepBoth(userId, candidate) ? true : null);
            return response;
        }
        List<KnowledgeFactEntity> members = knowledgeFactRepository.findAllById(candidate.getMergeMemberIds());
        // mezo-r36n9.606: an open card names only what „Igen” would really replace
        boolean open = candidate.getUserDecision() == null;
        List<String> mergeSources = candidate.getMergeMemberIds().stream()
                .flatMap(id -> members.stream()
                        .filter(m -> m.getId().equals(id) && userId.equals(m.getCreatedBy()))
                        .filter(m -> !open || isLive(m)))
                .map(KnowledgeFactEntity::getFactText)
                .toList();
        return mapper.toFactCandidateResponse(candidate, mergeSources);
    }

    /** mezo-r36n9.606: what a chat fact rests on, his own words. Null when the message is gone, he had something in it
     *  forgotten ({@code extractionBlocked}), or the stored quote is not literally his. */
    private String hisWords(UUID userId, LearnedFactEntity candidate) {
        if (candidate.getEvidenceQuote() == null || candidate.getDerivedFromMessageId() == null) {
            return null;
        }
        return messageRepository.findById(candidate.getDerivedFromMessageId())
                .filter(m -> userId.equals(m.getCreatedBy()) && !m.isDeleted() && !m.isExtractionBlocked())
                .map(m -> FactCardWording.hisWordsOrNull(candidate.getEvidenceQuote(), m.getContent()))
                .orElse(null);
    }

    /** Accept/refine on an ordinary candidate just mints the fact. On a merge candidate (S9,
     *  mezo-d6ivw.10) it mints the fact REGARDLESS — the user asked for this sentence — with the
     *  live members' reinforcement folded in, then mutes those still-live members onto it. A
     *  member muted meanwhile (e.g. by the auto-merge sweep) is left exactly as it is. */
    private UUID promoteDecision(UUID userId, String factText, LearnedFactEntity candidate) {
        if (!LearnedFactEntity.SOURCE_MERGE.equals(candidate.getSource())) {
            KnowledgeFactEntity target = currentTarget(userId, candidate);
            if (target != null) {
                return actOnTarget(userId, factText, candidate, target);
            }
            UUID newFactId = promote(userId, factText, candidate, 0);
            supersedeReplaced(userId, candidate, newFactId);
            return newFactId;
        }
        List<KnowledgeFactEntity> liveMembers = liveMergeMembers(userId, candidate);
        int reinforcement = liveMembers.stream().mapToInt(KnowledgeFactEntity::getReinforcementCount).sum();
        UUID newFactId = promote(userId, factText, candidate, reinforcement);
        Instant now = Instant.now();
        for (KnowledgeFactEntity member : liveMembers) {
            member.mute(KnowledgeFactEntity.MUTED_MERGED, now);
            member.replaceBy(newFactId);
            knowledgeFactRepository.save(member);
            eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, member.getId()));
        }
        return newFactId;
    }

    /** The still-live merge members (still in the prompt, not already superseded) — owner-checked,
     *  a member the user or another merge already touched since is simply skipped. */
    private List<KnowledgeFactEntity> liveMergeMembers(UUID userId, LearnedFactEntity candidate) {
        if (candidate.getMergeMemberIds() == null) {
            return List.of();
        }
        return knowledgeFactRepository.findAllById(candidate.getMergeMemberIds()).stream()
                .filter(m -> userId.equals(m.getCreatedBy()))
                .filter(FactCandidateService::isLive)
                .toList();
    }

    private static boolean isLive(KnowledgeFactEntity member) {
        return member.isIncludeInPrompt() && member.getSupersededBy() == null;
    }

    /**
     * Atlas 2.2 (mezo-r36n9.485.6): the live fact a CORRECT / REFINE / ARCHIVE proposal acts on, or {@code null} — no
     * such decision, or the fact is gone or no longer current (accepting then simply mints the sentence, like CREATE).
     * Row-driven, not switch-driven: only the decision engine writes these decisions, and what the proposal promised on
     * screen („Ezt pontosítja / lezárja: …”) is what accepting it does.
     */
    private KnowledgeFactEntity currentTarget(UUID userId, LearnedFactEntity candidate) {
        if (candidate.getTargetFactId() == null || !TARGETED.contains(candidate.getDecision())) {
            return null;
        }
        return knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(candidate.getTargetFactId(), userId)
                .filter(old -> CurrentFactRule.isCurrent(old, ownerToday.today()))
                .orElse(null);
    }

    private static final java.util.Set<String> TARGETED = java.util.Set.of(
            MemoryAction.CORRECT.name(), MemoryAction.REFINE.name(), MemoryAction.ARCHIVE.name());

    /**
     * Atlas 2.2: CORRECT / REFINE rewrite the target's text in place (the Tudás edit path — the fact keeps its id,
     * reinforcement and history; the text it had is kept on this proposal as {@code previous_text}); ARCHIVE closes
     * the target's validity the day before the end was said and mints nothing. Returns the fact the decision touched
     * when it holds the accepted sentence (CORRECT / REFINE), {@code null} for ARCHIVE.
     */
    private UUID actOnTarget(UUID userId, String factText, LearnedFactEntity candidate, KnowledgeFactEntity target) {
        if (MemoryAction.ARCHIVE.name().equals(candidate.getDecision())) {
            LocalDate end = statedOn(candidate).minusDays(1);
            LocalDate start = target.getValidFrom() != null ? target.getValidFrom()
                    : LocalDate.ofInstant(target.getCreatedAt(), ownerToday.zone());
            if (end.isBefore(start)) {
                // it began on (or after) the day it ended: the window moves back to that one day, so the fact stops
                // being current at once — valid_to may never precede valid_from (ck_knowledge_fact_validity)
                target.setValidFrom(end);
            }
            target.setValidTo(end);
            knowledgeFactRepository.save(target);
            eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, target.getId()));
            return null;
        }
        candidate.setPreviousText(target.getFactText());
        // Atlas 3.3: the wording it had becomes a history row of the fact itself (not switch-gated; a replayed accept
        // of the same proposal writes nothing twice)
        factRevisions.record(userId, target, factText, MemoryAction.CORRECT.name().equals(candidate.getDecision())
                ? io.mrkuhne.mezo.feature.companion.repository.FactRevisionQuery.KIND_CORRECTED
                : io.mrkuhne.mezo.feature.companion.repository.FactRevisionQuery.KIND_REFINED, candidate.getId());
        target.setFactText(factText);
        carryLabels(candidate, target);
        knowledgeFactRepository.save(target);
        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, target.getId()));
        return target.getId();
    }

    /**
     * A correction or refinement rewrites the fact in place, so the candidate's labels travel with its sentence: the
     * gate-checked validity end, duration, topic, explicitness and confidence when the candidate has them, and the
     * stricter of the two sensitivities — a sharper sentence may reveal more, never less.
     */
    private static void carryLabels(LearnedFactEntity candidate, KnowledgeFactEntity target) {
        if (candidate.getValidTo() != null) {
            if (target.getValidFrom() != null && candidate.getValidTo().isBefore(target.getValidFrom())) {
                // the correction says it ended before the fact is said to have begun: the window moves back to that
                // one day, as ARCHIVE does — valid_to may never precede valid_from (ck_knowledge_fact_validity)
                target.setValidFrom(candidate.getValidTo());
            }
            target.setValidTo(candidate.getValidTo());
        }
        if (candidate.getDuration() != null) {
            target.setDuration(candidate.getDuration());
        }
        if (candidate.getTopic() != null) {
            target.setTopic(candidate.getTopic());
        }
        if (candidate.getExplicitness() != null) {
            target.setExplicitness(candidate.getExplicitness());
        }
        if (candidate.getConfidence() != null) {
            target.setConfidence(candidate.getConfidence());
        }
        target.setSensitivity(StructuredFactGate.stricter(target.getSensitivity(), candidate.getSensitivity()));
    }

    /**
     * Atlas 1.2 (mezo-r36n9.485.2, switch {@code supersede-on-correction}): accepting a candidate that replaces a fact
     * (the extractor proposed it, code validated it) supersedes that fact — unless it is no longer current (deleted,
     * already superseded, or its validity ended meanwhile). Rejecting never reaches here, so the old fact stands.
     */
    private void supersedeReplaced(UUID userId, LearnedFactEntity candidate, UUID newFactId) {
        UUID replaced = candidateReplacement.replacedFactId(candidate);
        if (replaced == null) {
            return;
        }
        LocalDate today = ownerToday.today();
        knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(replaced, userId)
                .filter(old -> CurrentFactRule.isCurrent(old, today))
                .ifPresent(old -> factSupersession.supersede(userId, old, newFactId, startOf(candidate)));
    }

    /** Atlas 1.2 / 2.2: whether accepting supersedes {@code replaces_fact_id} — the 1.2 switch, or a SUPERSEDE the
     *  decision engine wrote (row-driven, like {@link #currentTarget}). */
    static boolean supersedes(LearnedFactEntity candidate, boolean supersedeSwitch) {
        return candidate.getReplacesFactId() != null
                && (supersedeSwitch || MemoryAction.SUPERSEDE.name().equals(candidate.getDecision()));
    }

    /** Atlas 1.2: a chat fact is true since the owner said it — the candidate was minted on that turn. */
    private LocalDate statedOn(LearnedFactEntity candidate) {
        return candidate.getCreatedAt() == null
                ? ownerToday.today()
                : LocalDate.ofInstant(candidate.getCreatedAt(), ownerToday.zone());
    }

    /**
     * Atlas 2.1: the fact's first day. A start the user stated wins over the day it was said; a window that already
     * ended still promotes (as a historical fact), so its start never lies after its end. A replacement takes over the
     * day it was said at the latest — the replaced fact is superseded on accept, so a later start would leave neither
     * current until then — and the replaced fact ends the day before this start (no gap, no overlap).
     */
    private LocalDate startOf(LearnedFactEntity candidate) {
        LocalDate stated = statedOn(candidate);
        LocalDate validFrom = candidate.getValidFrom() != null ? candidate.getValidFrom() : stated;
        if (candidateReplacement.replacedFactId(candidate) != null && validFrom.isAfter(stated)) {
            validFrom = stated;
        }
        if (candidate.getValidTo() != null && candidate.getValidTo().isBefore(validFrom)) {
            validFrom = candidate.getValidTo();
        }
        return validFrom;
    }

    private UUID promote(UUID userId, String factText, LearnedFactEntity candidate, int reinforcementCount) {
        KnowledgeFactEntity fact = new KnowledgeFactEntity();
        fact.setCreatedBy(userId);
        fact.setFactText(factText);
        fact.setValidFrom(startOf(candidate));
        fact.setValidTo(candidate.getValidTo());
        fact.setExplicitness(candidate.getExplicitness());
        fact.setSensitivity(candidate.getSensitivity());
        fact.setTopic(candidate.getTopic());
        fact.setConfidence(candidate.getConfidence());
        fact.setDuration(candidate.getDuration());
        fact.setCategory(candidate.getCategory());
        fact.setSource(sourceOf(candidate));
        fact.setOwner(candidate.getOwner());
        fact.setReinforcementCount(reinforcementCount);
        return knowledgeFactRepository.saveAndFlush(fact).getId();
    }

    /** The promoted fact inherits the CANDIDATE's provenance (mezo-d20.7.6) — hardcoding 'chat'
     *  would make an accepted weekly lesson lie about where it came from. S9: a merge proposal
     *  promotes as 'merge', never 'chat'. */
    private static String sourceOf(LearnedFactEntity candidate) {
        if (LearnedFactEntity.SOURCE_MERGE.equals(candidate.getSource())) {
            return KnowledgeFactEntity.SOURCE_MERGE;
        }
        return LearnedFactEntity.SOURCE_WEEKLY_REVIEW.equals(candidate.getSource())
                ? KnowledgeFactEntity.SOURCE_WEEKLY_REVIEW
                : KnowledgeFactEntity.SOURCE_CHAT;
    }

    private LearnedFactEntity getOwned(UUID userId, UUID candidateId) {
        return learnedFactRepository.findByIdAndCreatedByAndDeletedFalse(candidateId, userId)
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }
}
