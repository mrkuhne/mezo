package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.PatternDecisionRequest;
import io.mrkuhne.mezo.api.dto.PatternResponse;
import io.mrkuhne.mezo.feature.companion.HighlightCitationSource;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventPayloadEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.mapper.PatternTestPlanMapper;
import io.mrkuhne.mezo.feature.companion.repository.MemoryForgetVetoRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

/**
 * V3.1 pattern inbox: the list read + the Confirm/Monitor/Reject L2 decision. Unlike fact
 * candidates a pattern is a STANDING judgement — transitions between the three user states are
 * repeatable (a rejected pattern can be re-opened to monitoring, etc.); the nightly job only
 * refreshes {@code proposed}/{@code monitoring} rows.
 */
@Service
@RequiredArgsConstructor
@Slf4j
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class PatternService {

    private static final Map<String, String> DECISION_TO_STATUS = Map.of(
            "confirm", PatternEntity.STATUS_CONFIRMED,
            "monitor", PatternEntity.STATUS_MONITORING,
            "reject", PatternEntity.STATUS_REJECTED);

    /** S2 (mezo-d6ivw.2): who confirmed — recorded on the event and the fact's provenance. */
    public static final String CONFIRM_SOURCE_ENGINE = "engine";
    public static final String CONFIRM_SOURCE_USER = "user";

    /** mezo-r36n9.401: the {@code user_reply} channel of an L2 "Figyeljük" verdict (iPhone decks). */
    public static final String CHANNEL_DECISION = "decision";
    /** The reply choice the nightly lifecycle counts as positive ({@code HypothesisLifecycle.POSITIVE_CHOICES}). */
    static final String CHOICE_WATCH = "watch";

    private final PatternRepository patternRepository;
    private final KnowledgeFactRepository knowledgeFactRepository;
    private final MemoryForgetVetoRepository vetoRepository;
    /** S4 (mezo-eq85.4): the shared event-append helper — see PatternEventAppender. */
    private final PatternEventAppender patternEventAppender;
    private final PatternEventRepository patternEventRepository;
    private final CompanionMapper mapper;
    /** S2 (mezo-eq85.2): the test plan's series labels need a bean — see PatternTestPlanMapper. */
    private final PatternTestPlanMapper testPlanMapper;
    private final ApplicationEventPublisher eventPublisher;
    private final FactSupersession factSupersession;
    private final OwnerToday ownerToday;
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    private final ForgetVetoVectors vetoVectors;
    /** mezo-d20.7.7 — absent when the proactive switch is off; then the signal is null, not 0. */
    private final ObjectProvider<HighlightCitationSource> citationSource;

    public List<PatternResponse> list(UUID userId) {
        Map<UUID, Integer> cited = citedWeeks(userId);
        return patternRepository.findByCreatedByAndDeletedFalseOrderByLastDetectedAtDesc(userId)
                .stream()
                .filter(pattern -> !pattern.isForgotten())
                // mezo-r36n9.402: a retired true-by-construction row is not his to judge any more
                .filter(pattern -> !PatternEntity.STATUS_TRIVIAL.equals(pattern.getStatus()))
                .filter(pattern -> !pattern.isSleepingCatalogPair())
                .map(pattern -> mapper.toPatternResponse(pattern, citedWeeksOf(cited, pattern.getId()),
                        testPlanMapper.toWire(pattern.getTestPlan())))
                .toList();
    }

    /**
     * mezo-d20.7.7 — the weekly review's highlight feedback, read as a SEPARATE signal.
     *
     * <p>A highlight is the companion selecting its own material, not a measurement, so it is
     * deliberately kept out of {@code confidence}: that number is a statistic (Pearson r/n/p, or
     * the V3.2 four-factor critique) and stays NULL for statistical rows on purpose — honest
     * small-n, the FE renders "tanulom". Letting a citation tally fill or raise it would let
     * prose overwrite a statistic, and would make one number mean two incomparable things. A
     * citation likewise never touches {@code status}: promotion is Daniel's judgement (and the
     * one thing the loop must never do on its own).
     *
     * <p>{@code null} when the port is absent (weekly reviews off) — not measurable is not zero.
     */
    private Map<UUID, Integer> citedWeeks(UUID userId) {
        HighlightCitationSource source = citationSource.getIfAvailable();
        return source == null ? null : source.citedWeeks(userId, HighlightCitationSource.KIND_PATTERN);
    }

    private static Integer citedWeeksOf(Map<UUID, Integer> cited, UUID patternId) {
        return cited == null ? null : cited.getOrDefault(patternId, 0);
    }

    @Transactional
    public PatternResponse decide(UUID userId, UUID patternId, PatternDecisionRequest request) {
        PatternEntity pattern = patternRepository.findByIdAndCreatedByAndDeletedFalse(patternId, userId)
                // S6: a forgotten row is gone for the user — a decision must not revive it
                .filter(p -> !p.isForgotten())
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("COMPANION_PATTERN_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        String status = DECISION_TO_STATUS.get(request.getDecision());
        if (status == null) {
            // unreachable while the contract pattern holds — honest 400 if it ever drifts
            throw new SystemRuntimeErrorException(
                    SystemMessage.field("VALIDATION_INVALID_VALUE", "decision").build());
        }
        if (PatternEntity.STATUS_CONFIRMED.equals(status)) {
            // the Minták L2 decision is the USER's — see CONFIRM_SOURCE_USER
            applyConfirm(userId, pattern, CONFIRM_SOURCE_USER);
        } else {
            pattern.setStatus(status);
            // S1 (mezo-tk88.1): every transition is part of the pattern's durable story — the
            // decision-status event fires on EVERY decide(), not just the first confirm.
            recordEvent(pattern, status, PatternEventPayloadEnvelope.empty());
            if (PatternEntity.STATUS_MONITORING.equals(status)) {
                recordWatchReply(userId, pattern);
            }
            // mezo-b3pp.31: the mirror. An un-confirmed pattern must stop asserting itself in the
            // graph — the consumer re-reads the status, so publishing on every non-confirm branch
            // (including a reject that was never confirmed) is safe and keeps the rule simple.
            eventPublisher.publishEvent(new PatternRetractedEvent(userId, pattern.getId()));
        }
        PatternEntity saved = patternRepository.saveAndFlush(pattern);
        return mapper.toPatternResponse(saved, citedWeeksOf(citedWeeks(userId), saved.getId()),
                testPlanMapper.toWire(saved.getTestPlan()));
    }

    /**
     * S2 (mezo-eq85.2): the confirm branch of {@link #decide}, extracted so the nightly engine can
     * confirm a hypothesis through the EXACT same body — one confirm, one meaning. The caller owns
     * the {@code saveAndFlush} of the pattern itself (both callers do it right after).
     *
     * <p>V3.3: the learning loop closes — a FIRST confirm promotes the pattern into a durable
     * knowledge fact (source=pattern, linked back); later un-confirms leave the fact alone (it is
     * Daniel's knowledge now — the Knowledge tab owns its lifecycle). The {@code promoted} event
     * fires AFTER the decision event — the promotion happens BECAUSE of the decision.
     *
     * <p>S2 (mezo-d6ivw.2): {@code source} ({@link #CONFIRM_SOURCE_ENGINE} or
     * {@link #CONFIRM_SOURCE_USER}) rides the decision event's payload and the promoted fact's
     * provenance — one confirm, one meaning, but the WHO stays attributable.
     */
    @Transactional
    public void applyConfirm(UUID userId, PatternEntity pattern, String source) {
        pattern.setStatus(PatternEntity.STATUS_CONFIRMED);
        recordEvent(pattern, PatternEntity.STATUS_CONFIRMED, PatternEventPayloadEnvelope.confirmed(source));
        promoteIfFirst(userId, pattern, source);
        // W2.2 (mezo-b3pp.7): every confirm re-syncs the graph node; the promotion itself is
        // an idempotent UPSERT, so a re-confirm costs nothing and never duplicates.
        eventPublisher.publishEvent(new PatternConfirmedEvent(userId, pattern.getId()));
    }

    /**
     * The nightly engine's confirm. Atlas 3.2 residual (mezo-r36n9.485.31, switch {@code background-synthesis}): the
     * engine never confirms what the owner made Atlas forget — a confirmed pattern speaks on its own (graph node,
     * insights tool), so holding back only the fact would still tell the sentence. The row then keeps its status; when
     * the check could not run (embedding outage) the next night asks again. Returns whether it was confirmed.
     */
    @Transactional
    public boolean applyEngineConfirm(UUID userId, PatternEntity pattern) {
        if (atlas.backgroundSynthesis() && !engineMayConfirm(userId, pattern)) {
            log.info("Pattern {} of user {} not confirmed by the engine: forgotten, or the check could not run",
                    pattern.getId(), userId);
            return false;
        }
        applyConfirm(userId, pattern, CONFIRM_SOURCE_ENGINE);
        return true;
    }

    /** The pattern-id veto, then its fact text and its title: word for word, then as a paraphrase. */
    private boolean engineMayConfirm(UUID userId, PatternEntity pattern) {
        if (vetoRepository.existsByCreatedByAndDomainAndVetoKeyAndDeletedFalse(
                userId, MemoryForgetVetoEntity.DOMAIN_PATTERN, pattern.getId().toString())) {
            return false;
        }
        if (pattern.getPromotedFactId() != null && knowledgeFactRepository
                .findByIdAndCreatedByAndDeletedFalse(pattern.getPromotedFactId(), userId).isPresent()) {
            return true; // the owner's own word already made it a fact, and he still keeps it
        }
        return java.util.stream.Stream.of(
                        FactTextComposer.compose(pattern.getKind(), pattern.getTitle(), pattern.getMechanism()),
                        pattern.getTitle())
                .filter(text -> text != null && !text.isBlank()).distinct()
                .noneMatch(text -> forgottenOrUnknown(userId, text));
    }

    private boolean forgottenOrUnknown(UUID userId, String text) {
        if (vetoRepository.existsByCreatedByAndDomainAndVetoKeyAndDeletedFalse(userId,
                MemoryForgetVetoEntity.DOMAIN_FACT_TEXT, MemoryForgetVetoEntity.factTextVetoKey(text))) {
            return true;
        }
        ForgetVetoVectors.Check check = vetoVectors.check(userId, text);
        return check == ForgetVetoVectors.Check.RESTATES || check == ForgetVetoVectors.Check.UNKNOWN;
    }

    /**
     * S2 (mezo-d6ivw.2): the user's "Igen, ez igaz rám". A plan-less row has nothing left to
     * measure — the confirm is terminal. A planned row keeps monitoring: the fact exists from
     * this moment (the user's word is enough), and the engine's own later confirm strengthens
     * and freezes as before.
     *
     * <p>S2 delta (final-review adjudications 2026-09-25): a drift row ({@link
     * PatternEntity#isDrift()}) is always plan-less; its confirm is an automatic replacement —
     * see {@link #applyDriftConfirm}.
     */
    @Transactional
    public void applyUserConfirm(UUID userId, PatternEntity pattern) {
        if (pattern.getTestPlan() == null) {
            if (pattern.isDrift()) {
                applyDriftConfirm(userId, pattern);
                return;
            }
            applyConfirm(userId, pattern, CONFIRM_SOURCE_USER);
            return;
        }
        promoteIfFirst(userId, pattern, CONFIRM_SOURCE_USER);
    }

    /**
     * S6 (mezo-d6ivw.6, owner decision 4): confirming a drift card is an automatic replacement.
     * The drifted claim (the row's title — the recheck's {@code claim}) becomes a NEW fact through
     * the normal confirm path, and the ORIGINAL fact is muted with a visible reason and a link to
     * its successor. The user may re-enable the old one from the hub. Fail-open: a missing or
     * already-gone original means promote only.
     */
    private void applyDriftConfirm(UUID userId, PatternEntity drift) {
        applyConfirm(userId, drift, CONFIRM_SOURCE_USER);
        UUID freshFactId = drift.getPromotedFactId();
        if (freshFactId == null) return; // vetoed or already promoted — nothing to supersede with
        // Atlas 1.2 (mezo-r36n9.485.2): the one supersession writer, shared with accepted corrections
        LocalDate freshFrom = knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(freshFactId, userId)
                .map(KnowledgeFactEntity::getValidFrom).orElse(null);
        originalFactOf(userId, drift).ifPresentOrElse(old -> factSupersession.supersede(userId, old, freshFactId, freshFrom),
                () -> log.info("Drift supersession: no live original fact for drift row {} of user {} — promote only",
                drift.getId(), userId));
    }

    private Optional<KnowledgeFactEntity> originalFactOf(UUID userId, PatternEntity drift) {
        UUID originalId;
        try {
            originalId = UUID.fromString(drift.getPairKey().substring(PatternEntity.PAIR_KEY_DRIFT_PREFIX.length()));
        } catch (IllegalArgumentException e) {
            return Optional.empty();
        }
        return patternRepository.findByIdAndCreatedByAndDeletedFalse(originalId, userId)
                .map(PatternEntity::getPromotedFactId)
                .flatMap(factId -> knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(factId, userId));
    }

    private void promoteIfFirst(UUID userId, PatternEntity pattern, String source) {
        if (pattern.getPromotedFactId() != null) return;
        // S6 (mezo-d6ivw.6): a forgotten observation's knowledge is never re-minted.
        if (vetoRepository.existsByCreatedByAndDomainAndVetoKeyAndDeletedFalse(
                userId, MemoryForgetVetoEntity.DOMAIN_PATTERN, pattern.getId().toString())) return;
        pattern.setPromotedFactId(promote(userId, pattern, source));
        recordEvent(pattern, PatternEventEntity.KIND_PROMOTED,
                PatternEventPayloadEnvelope.promoted(pattern.getPromotedFactId()));
        // the fact's own graph node syncs now, not at the nightly reconcile
        eventPublisher.publishEvent(new KnowledgeFactPromotedEvent(userId, pattern.getPromotedFactId()));
    }

    /**
     * v1 category heuristic: physiology/trigger → health, response → train (documented).
     *
     * <p>S8: the fact text is the mechanism sentence (FactTextComposer); the veto key follows the
     * new text automatically (ForgetService keys on fact_text), the pattern-id veto still guards
     * re-minting.
     */
    private UUID promote(UUID userId, PatternEntity pattern, String source) {
        KnowledgeFactEntity fact = new KnowledgeFactEntity();
        fact.setCreatedBy(userId);
        fact.setFactText(FactTextComposer.compose(pattern.getKind(), pattern.getTitle(), pattern.getMechanism()));
        fact.setCategory("response".equals(pattern.getCategory()) ? "train" : "health");
        fact.setSource(KnowledgeFactEntity.SOURCE_PATTERN);
        fact.setValidFrom(ownerToday.today()); // Atlas 1.2: true since the owner confirmed it
        fact.setProvenance(MemoryProvenanceEnvelope.patternPromotion(pattern.getId(), source));
        return knowledgeFactRepository.saveAndFlush(fact).getId();
    }

    /**
     * mezo-r36n9.401: "Figyeljük" on a tested reflection hypothesis is the user's positive word.
     * The nightly lifecycle confirms a monitoring row only after a hit streak AND at least one
     * positive {@code user_reply} — the bare status move never counted, so rows with 30 straight
     * hits stayed "figyeljük" forever. One reply per row: a repeated tap must not inflate belief.
     * Statistical rows (the Pearson job's property) and plan-less rows have nothing to re-test.
     */
    private void recordWatchReply(UUID userId, PatternEntity pattern) {
        if (!pattern.isReflectionOwned() || pattern.getTestPlan() == null) return;
        boolean alreadyPositive = patternEventRepository
                .findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(userId, pattern.getId()).stream()
                .anyMatch(e -> PatternEventEntity.KIND_USER_REPLY.equals(e.getKind())
                        && e.getPayload() != null && e.getPayload().choice() != null
                        && Set.of(CHOICE_WATCH, "confirm").contains(e.getPayload().choice()));
        if (alreadyPositive) return;
        recordEvent(pattern, PatternEventEntity.KIND_USER_REPLY,
                PatternEventPayloadEnvelope.userReply(CHANNEL_DECISION, CHOICE_WATCH, null));
    }

    /** S1 (mezo-tk88.1): the L2 decisions are part of the pattern's durable story. */
    private void recordEvent(PatternEntity pattern, String kind, PatternEventPayloadEnvelope payload) {
        patternEventAppender.append(pattern.getCreatedBy(), pattern.getId(), kind, payload);
    }
}
