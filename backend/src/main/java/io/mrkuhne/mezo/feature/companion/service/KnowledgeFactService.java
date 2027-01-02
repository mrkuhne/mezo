package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.CreateFactRequest;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.HighlightCitationSource;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.entity.FactMergeLedgerEntity;
import io.mrkuhne.mezo.feature.companion.entity.FactOwner;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.repository.FactMergeLedgerRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/** V1.1 knowledge facts — CRUD spine + the top-N prompt-injection block (roadmap §V1.1, spec §3 L3). */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class KnowledgeFactService {

    /** The injection block header — appended as a sibling block on every channel (facts-always,
     *  mezo-d6ivw.8). Passive use; S8 (mezo-d6ivw.12) allows a rare, natural acknowledgement —
     *  "never cite the remembering" contradicted the honest-memory voice. */
    public static final String FACTS_HEADER =
            "\n\nMEGERŐSÍTETT TÉNYEK {{NÉV}} személyéről (legfontosabb elöl):\n"
            + "Ezeket tudod róla korábbról. Használd természetesen, amikor releváns — ne sorold fel. "
            + "Ritkán, ha illik, egy félmondatban jelezheted, hogy tudod („ahogy mondtad…\").\n";

    /** The V3.3 acknowledgment header — freshly promoted pattern-facts the companion mentions once. */
    public static final String NEW_PATTERN_FACTS_HEADER =
            "\n\nÚJ FELISMERÉSEK (nemrég megerősített minták — említsd meg természetesen, hogy ezt megtanultad):\n";

    /** Deterministic Hungarian labels for the category enum — the snapshot's labelled-block idiom. */
    private static final Map<String, String> CATEGORY_LABELS = Map.of(
            "train", "edzés",
            "fuel", "étkezés",
            "health", "egészség",
            "life", "élet");

    /** Owner → category: the inverse of {@link FactOwner}'s category fallback (szunya is sleep,
     *  which falls back to health). */
    private static final Map<String, String> CATEGORY_BY_OWNER =
            Map.of("mocor", "train", "falat", "fuel", "deru", "health", "szunya", "health", "mezo", "life");

    private final KnowledgeFactRepository repository;
    private final PatternRepository patternRepository;
    private final CompanionProperties properties;
    private final CompanionMapper mapper;
    private final ApplicationEventPublisher eventPublisher;
    /** mezo-d20.7.7 — absent when the proactive switch is off; then the signal is null, not 0. */
    private final ObjectProvider<HighlightCitationSource> citationSource;
    private final PromptPersona promptPersona;
    /** Atlas 4.2 (sensitivity-gate): which facts a channel may carry. */
    private final SensitivityGate gate;
    private final LearnedFactRepository learnedFactRepository;
    private final FactMergeLedgerRepository mergeLedgerRepository;
    private final OwnerToday ownerToday;
    private final CurrentFactRule currentFactRule;
    private final FactOwnerLock ownerLock;
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    /** Atlas 3.1: the picture that renders the facts while user-model is on — lazy, it reads this service's facts. */
    private final ObjectProvider<io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService> userModel;
    /** Atlas 3.3: the earlier-wording writer (the editor) and the history the fact API carries while the switch is on. */
    private final io.mrkuhne.mezo.feature.companion.service.history.FactRevisions factRevisions;
    private final io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService factHistory;

    public List<KnowledgeFactResponse> list(UUID userId) {
        // V3.3 evidence link: pattern-sourced facts carry their promoting pattern's title
        Map<UUID, String> patternTitleByFactId = patternRepository
                .findByCreatedByAndPromotedFactIdIsNotNullAndDeletedFalse(userId).stream()
                .filter(p -> !p.isForgotten()) // its sentence is forgotten, the fact it once promoted may live on
                .collect(Collectors.toMap(PatternEntity::getPromotedFactId, PatternEntity::getTitle,
                        (first, second) -> first));
        // S6 (mezo-d6ivw.6): the chat turn behind each accepted candidate — one read, not one per fact
        Map<UUID, UUID> sourceMessageByFactId = learnedFactRepository
                .findByCreatedByAndPromotedFactIdIsNotNullAndDeletedFalse(userId).stream()
                .filter(c -> c.getDerivedFromMessageId() != null)
                .collect(Collectors.toMap(LearnedFactEntity::getPromotedFactId,
                        LearnedFactEntity::getDerivedFromMessageId, (first, second) -> first));
        Map<UUID, Integer> cited = citedWeeks(userId);
        List<KnowledgeFactEntity> facts =
                repository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId);
        // Atlas 3.3: empty while change-history is off — then no history field is set and the JSON is unchanged
        var histories = factHistory.historiesOf(userId, facts);
        return facts.stream()
                .map(fact -> withHistory(mapper.toKnowledgeFactResponse(fact, patternTitleByFactId.get(fact.getId()),
                        citedWeeksOf(cited, fact.getId()), sourceMessageByFactId.get(fact.getId())),
                        fact, histories.get(fact.getId())))
                .toList();
    }

    /**
     * Atlas 3.3 (switch {@code change-history}): the validity window, whether the fact is over and its earlier
     * versions on the response. {@code history} null (switch off) leaves the response exactly as the mapper made it.
     */
    private KnowledgeFactResponse withHistory(KnowledgeFactResponse response, KnowledgeFactEntity fact,
            io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService.History history) {
        if (history == null) {
            return response;
        }
        response.setValidFrom(fact.getValidFrom());
        response.setValidTo(fact.getValidTo());
        response.setEnded(history.ended());
        response.setCanReopen(history.ended() && atlas.settleConflicts() ? true : null);
        response.setEndedHow(history.endedHow() == null ? null
                : KnowledgeFactResponse.EndedHowEnum.fromValue(history.endedHow()));
        response.setHistory(history.earlier().stream()
                .map(v -> io.mrkuhne.mezo.api.dto.FactHistoryEntry.builder()
                        .text(v.text()).from(v.from()).until(v.until())
                        .how(io.mrkuhne.mezo.api.dto.FactHistoryEntry.HowEnum.fromValue(v.how()))
                        .build())
                .toList());
        return response;
    }

    private KnowledgeFactResponse withHistory(UUID userId, KnowledgeFactResponse response, KnowledgeFactEntity fact) {
        return factHistory.on() ? withHistory(response, fact, factHistory.historyOf(userId, fact)) : response;
    }

    /**
     * mezo-d20.7.7 — the weekly review's highlight feedback for facts, read as a SEPARATE signal.
     *
     * <p>{@code reinforcementCount} is deliberately NOT widened to cover it. That field means "the
     * user re-stated/re-confirmed this fact"; the companion citing its own knowledge in its own
     * weekly write-up is not a re-confirmation, it is the same claim coming back around. Folding
     * one into the other would let the model inflate its own evidence — the same call
     * {@code WeeklyLessonService} made when it refused to reinforce on a weekly duplicate
     * (mezo-d20.7.6). {@code null} when the port is absent — not measurable is not zero.
     */
    private Map<UUID, Integer> citedWeeks(UUID userId) {
        HighlightCitationSource source = citationSource.getIfAvailable();
        return source == null ? null : source.citedWeeks(userId, HighlightCitationSource.KIND_FACT);
    }

    private static Integer citedWeeksOf(Map<UUID, Integer> cited, UUID factId) {
        return cited == null ? null : cited.getOrDefault(factId, 0);
    }

    @Transactional
    public KnowledgeFactResponse create(UUID userId, CreateFactRequest request) {
        KnowledgeFactEntity fact = new KnowledgeFactEntity();
        fact.setCreatedBy(userId);
        fact.setFactText(request.getFactText());
        fact.setCategory(request.getCategory());
        fact.setSource(KnowledgeFactEntity.SOURCE_MANUAL);
        fact.setValidFrom(ownerToday.today()); // Atlas 1.2: a fact is true since the day it was stated
        // saveAndFlush so @CreationTimestamp is populated before mapping
        KnowledgeFactEntity saved = repository.saveAndFlush(fact);
        // a just-created fact has no citations yet — but 0 and "not measurable" are still
        // different answers, so the port decides which one this is
        return withHistory(userId,
                mapper.toKnowledgeFactResponse(saved, null, citedWeeksOf(citedWeeks(userId), saved.getId())), saved);
    }

    /** Partial update — only the provided fields are applied (contract: UpdateFactRequest). */
    @Transactional
    public KnowledgeFactResponse update(UUID userId, UUID factId, UpdateFactRequest request) {
        ownerLock.lock(userId); // before the read: a merge or a forget of the same fact finishes first
        KnowledgeFactEntity fact = getOwned(userId, factId);
        if (request.getFactText() != null) {
            // Atlas 3.3: the editor rewrites in place — the wording it had is kept as an earlier version (not
            // switch-gated; an unchanged text writes nothing)
            factRevisions.record(userId, fact, request.getFactText(),
                    io.mrkuhne.mezo.feature.companion.repository.FactRevisionQuery.KIND_EDITED, null);
            if (!request.getFactText().equals(fact.getFactText())) {
                // Atlas 4.2: the labels belonged to the earlier wording — labelled again. Not switch-gated: a label
                // that outlived its text would mislead the gate the day it is switched on
                fact.setSensitivity(null);
                fact.setTopic(null);
            }
            fact.setFactText(request.getFactText());
        }
        if (request.getCategory() != null) {
            String category = request.getCategory().getValue();
            // mezo-plbev item 3: re-derive the owner ONLY when it still carries the OLD
            // category's default (nobody named it explicitly) — an owner the team gave by name
            // (e.g. szunya on a health fact, via the sleep-lexicon backfill or a live producer)
            // must survive a category edit untouched.
            if (fact.getOwner().equals(FactOwner.forCategory(fact.getCategory()))) {
                fact.setOwner(FactOwner.forCategory(category));
            }
            fact.setCategory(category);
        }
        if (request.getIncludeInPrompt() != null) {
            boolean include = request.getIncludeInPrompt();
            if (include && !fact.isIncludeInPrompt()) {
                rememberMergeUndo(userId, fact);
                returnReinforcement(userId, fact);
                fact.unmute();
            } else if (!include && fact.isIncludeInPrompt()) {
                // S6 (mezo-d6ivw.6): the user's own toggle — "te hallgattattad el". An already
                // muted fact keeps its original reason (a no-op toggle never rewrites history).
                fact.mute(KnowledgeFactEntity.MUTED_USER, Instant.now());
            }
        }
        // mezo-b3pp.30: include_in_prompt is the user's kill-switch for EVERY injection channel,
        // and the knowledge graph is one of them — GraphMemoryRetriever offers
        // the walked edges to the same recall. Published on every
        // update, unconditionally: the consumer re-derives whether the fact still qualifies, and
        // this service must not learn about the graph switch (with the graph off, no bean
        // consumes this).
        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, factId));
        KnowledgeFactEntity saved = repository.save(fact);
        return withHistory(userId,
                mapper.toKnowledgeFactResponse(saved, null, citedWeeksOf(citedWeeks(userId), factId)), saved);
    }

    /**
     * „Így van" (mezo-r36n9.319): the owner confirms the fact is still true — one more reinforcement,
     * stamped as his own confirmation. His own act, so the learning pause does not gate it.
     */
    @Transactional
    public KnowledgeFactResponse confirm(UUID userId, UUID factId) {
        ownerLock.lock(userId);
        KnowledgeFactEntity fact = getOwned(userId, factId);
        Instant now = Instant.now();
        fact.setReinforcementCount(fact.getReinforcementCount() + 1);
        fact.setLastReinforcedAt(now);
        fact.setOwnerConfirmedAt(now);
        KnowledgeFactEntity saved = repository.save(fact);
        return withHistory(userId,
                mapper.toKnowledgeFactResponse(saved, null, citedWeeksOf(citedWeeks(userId), factId)), saved);
    }

    /**
     * „Megint igaz” (mezo-r36n9.485.25, switch {@code settle-conflicts}): an ended fact is current again. The validity end
     * goes (with the „temporary” mark that would call for one), the start stays — the usual reason is a wrong closing —
     * and it counts as his own confirmation. A fact that is not ended is returned as it is (a second tap); when a current
     * fact already says the same sentence, reopening would only make a twin, so it is refused.
     */
    @Transactional
    public KnowledgeFactResponse reopen(UUID userId, UUID factId) {
        if (!atlas.settleConflicts()) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
        }
        ownerLock.lock(userId);
        KnowledgeFactEntity fact = getOwned(userId, factId);
        LocalDate today = ownerToday.today();
        if (isEnded(fact, today)) {
            String key = MemoryForgetVetoEntity.factTextVetoKey(fact.getFactText());
            boolean twin = repository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId)
                    .stream().filter(f -> CurrentFactRule.isCurrent(f, today))
                    .anyMatch(f -> key.equals(MemoryForgetVetoEntity.factTextVetoKey(f.getFactText())));
            if (twin) {
                throw new SystemRuntimeErrorException(
                        SystemMessage.error("COMPANION_FACT_ALREADY_CURRENT").build(), HttpStatus.CONFLICT);
            }
            fact.setValidTo(null);
            if (StructuredFactGate.TEMPORARY.equals(fact.getDuration())) {
                fact.setDuration(null);
            }
            Instant now = Instant.now();
            fact.setReinforcementCount(fact.getReinforcementCount() + 1);
            fact.setLastReinforcedAt(now);
            fact.setOwnerConfirmedAt(now);
            repository.save(fact);
            answerOpenProposals(userId, fact, key);
            eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, factId)); // its derived copies come back
        }
        return withHistory(userId,
                mapper.toKnowledgeFactResponse(fact, null, citedWeeksOf(citedWeeks(userId), factId)), fact);
    }

    /** He may have said the ended sentence again since: that open proposal is answered too, or „Igen” on it would make a
     *  second, identical fact. */
    private void answerOpenProposals(UUID userId, KnowledgeFactEntity fact, String key) {
        learnedFactRepository.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(userId).stream()
                .filter(c -> key.equals(MemoryForgetVetoEntity.factTextVetoKey(c.getCandidateText())))
                .forEach(c -> {
                    c.setUserDecision(LearnedFactEntity.DECISION_ACCEPT);
                    c.setPromotedFactId(fact.getId());
                    learnedFactRepository.save(c);
                });
    }

    private static boolean isEnded(KnowledgeFactEntity fact, LocalDate today) {
        return fact.getSupersededBy() == null && fact.getValidTo() != null && fact.getValidTo().isBefore(today);
    }

    /**
     * S9 final-review I1 (mezo-d6ivw.10): reviving a merged-away fact is an UNDO — the pair
     * {revived, survivor} goes into the once-ever merge ledger (kind 'auto') BEFORE
     * {@code unmute()} clears the link, so no later weekly sweep folds it back in. Idempotent.
     */
    private void rememberMergeUndo(UUID userId, KnowledgeFactEntity fact) {
        if (!KnowledgeFactEntity.MUTED_MERGED.equals(fact.getMutedReason()) || fact.getSupersededBy() == null) {
            return;
        }
        String memberKey = FactMergeLedgerEntity.keyOf(List.of(fact.getId(), fact.getSupersededBy()));
        if (mergeLedgerRepository.existsByCreatedByAndMemberKeyAndDeletedFalse(userId, memberKey)) {
            return;
        }
        FactMergeLedgerEntity undo = new FactMergeLedgerEntity();
        undo.setCreatedBy(userId);
        undo.setMemberKey(memberKey);
        undo.setKind(FactMergeLedgerEntity.KIND_AUTO);
        mergeLedgerRepository.save(undo);
    }

    /**
     * The merge folded this fact's reinforcement into its successor; the undo takes it out again (never below one). A
     * successor that was itself merged away handed the share on, so every fact along the merge links gives it back.
     */
    private void returnReinforcement(UUID userId, KnowledgeFactEntity fact) {
        if (!atlas.decisionEngine()) {
            return;
        }
        KnowledgeFactEntity link = fact;
        Set<UUID> seen = new HashSet<>();
        while (link != null && KnowledgeFactEntity.MUTED_MERGED.equals(link.getMutedReason())
                && link.getSupersededBy() != null && seen.add(link.getSupersededBy())) {
            link = repository.findByIdAndCreatedByAndDeletedFalse(link.getSupersededBy(), userId).orElse(null);
            if (link != null) {
                link.setReinforcementCount(Math.max(1, link.getReinforcementCount() - fact.getReinforcementCount()));
                repository.save(link);
            }
        }
    }

    /**
     * The facts-always injection block (mezo-d6ivw.8): EVERY prompt-included fact, strongest by
     * reinforcement (then newest) first, one Hungarian-labelled line each; "" when the user has
     * no qualifying facts (no empty header).
     *
     * <p>mezo-d20.7.7 — the ONE place the weekly citation signal actually acts, and it acts as a
     * TIE-BREAKER ONLY: {@code reinforcementCount} still decides, citations only order facts the
     * user has confirmed EQUALLY often, and newest-first still breaks the remaining ties. A fact
     * the companion leaned on for four weeks can therefore edge out an equally-confirmed fact
     * nobody has used since it was created — and can never overtake a fact the user actually
     * re-stated more often. That ceiling is the point: a highlight is the model's own selection,
     * so it may only sort what the real signal has already made indistinguishable.
     */
    public String renderPromptBlock(UUID userId) {
        return renderPromptBlock(userId, gate.proactive());
    }

    /**
     * The block with the areas a channel may carry. Without them it is written for a message Atlas starts by itself
     * (Atlas 4.2, sensitivity-gate): no relationship and no special fact; every fact while the gate is off.
     */
    public String renderPromptBlock(UUID userId, OpenAreas areas) {
        // Atlas 3.1 (user-model): the compact picture replaces the dump on every channel that asks for this block
        var picture = atlas.userModel() ? userModel.getIfAvailable() : null;
        if (picture != null) {
            return picture.compactBlock(userId, false, areas);
        }
        List<KnowledgeFactEntity> facts = topFactsForPrompt(userId).stream().filter(areas::allows).toList();
        if (facts.isEmpty()) {
            return "";
        }
        StringBuilder block = new StringBuilder(promptPersona.render(userId, FACTS_HEADER));
        // Atlas 2.1 (structured-extraction + trust-fence): each line says since when and from whom — moved here from 1.4
        boolean provenance = atlas.structuredExtraction() && atlas.trustFence();
        for (KnowledgeFactEntity fact : facts) {
            block.append("- (")
                    .append(CATEGORY_LABELS.getOrDefault(fact.getCategory(), fact.getCategory()))
                    .append(") ")
                    .append(fact.getFactText())
                    .append(provenance ? provenanceSuffix(fact) : "")
                    .append('\n');
        }
        return block.toString();
    }

    private static final String LIMITS_HEADER =
            "[Egészségi korlátok: ehhez igazodjon a tanács; másra ne használd, okot ne vonj le belőlük]\n";

    /**
     * Only the facts that restrict what may be advised (health category or health mark), from the same source and gate
     * as {@link #renderPromptBlock}: the advice card must not speak against an allergy or an injury (mezo-r36n9.573).
     */
    public String renderHealthLimitsBlock(UUID userId) {
        String lines = topFactsForPrompt(userId).stream()
                .filter(gate.proactive()::allows)
                .filter(f -> "health".equals(f.getCategory()) || Sensitivity.HEALTH.equals(f.getSensitivity()))
                .map(f -> "- " + f.getFactText() + "\n")
                .collect(java.util.stream.Collectors.joining());
        return lines.isEmpty() ? "" : LIMITS_HEADER + lines;
    }

    private static final String OPENED_HEADER = "\n\n[Tények a kérdés területéhez]\n";

    /** Who the fact came from, as Boop should weigh it. */
    private static final Map<String, String> SOURCE_WORDS = Map.of(
            KnowledgeFactEntity.SOURCE_CHAT, "te mondtad",
            KnowledgeFactEntity.SOURCE_TEAM_CHAT, "te mondtad",
            KnowledgeFactEntity.SOURCE_MANUAL, "te írtad",
            KnowledgeFactEntity.SOURCE_QUESTION, "te válaszoltad",
            KnowledgeFactEntity.SOURCE_WEEKLY_REVIEW, "heti átnézésből",
            KnowledgeFactEntity.SOURCE_PATTERN, "Boop észrevétele",
            KnowledgeFactEntity.SOURCE_PERSON_FACT, "te mondtad",
            KnowledgeFactEntity.SOURCE_MERGE, "összevont");

    /**
     * Atlas 2.1 (mezo-r36n9.485.5): „ (2026-11 óta · te mondtad)”, „ (2027-01 óta, 2027-01-31-ig · te mondtad ·
     * feltételezés)”. Month precision for the start (the day a fact was said is rarely the day it became true), the day
     * for an end the user named. Nothing for an unknown start and source.
     */
    public static String provenanceSuffix(KnowledgeFactEntity fact) {
        List<String> parts = new java.util.ArrayList<>();
        String time = (fact.getValidFrom() == null ? "" : fact.getValidFrom().toString().substring(0, 7) + " óta")
                + (fact.getValidTo() == null ? "" : (fact.getValidFrom() == null ? "" : ", ") + fact.getValidTo() + "-ig");
        if (!time.isEmpty()) {
            parts.add(time);
        }
        String source = SOURCE_WORDS.get(fact.getSource());
        if (source != null) {
            parts.add(source);
        }
        if ("inferred".equals(fact.getExplicitness())) {
            parts.add("feltételezés");
        }
        return parts.isEmpty() ? "" : " (" + String.join(" · ", parts) + ")";
    }

    /** The facts a weekly merge replaced with this one (they stay stored, muted, linked to it). */
    public List<KnowledgeFactEntity> mergedInto(UUID userId, UUID factId) {
        return repository.findByCreatedByAndSupersededByAndDeletedFalse(userId, factId).stream()
                .filter(f -> KnowledgeFactEntity.MUTED_MERGED.equals(f.getMutedReason())).toList();
    }

    /**
     * Facts-always (mezo-d6ivw.8): every enabled fact, strongest first; {@code promptCap} is a
     * safety brake, not a working limit — a trim is WARN-logged so the day the list outgrows the
     * cap is visible (the answer then is consolidation, tracked separately, not rank-and-drop).
     * The citation tie-breaker still orders equal-reinforcement groups when it is measurable.
     */
    /** mezo-r36n9.371: the facts-always list exactly as the chat prompt carries it (same order, same cap) — what the
     *  post-hoc answer attribution offers as the facts Boop saw. */
    public List<KnowledgeFactEntity> promptFacts(UUID userId, String question, java.util.Set<UUID> recalled) {
        return promptFacts(userId, question, recalled, gate.forQuestion(userId, null, question));
    }

    public List<KnowledgeFactEntity> promptFacts(UUID userId, String question, java.util.Set<UUID> recalled,
            OpenAreas areas) {
        // Atlas 3.1 (user-model): the chat was given the compact picture, this question's detail and the recalled
        // facts — not every fact
        var picture = atlas.userModel() ? userModel.getIfAvailable() : null;
        return picture == null ? topFactsForPrompt(userId).stream().filter(areas::allows).toList()
                : picture.offeredFacts(userId, question, recalled, areas);
    }

    /**
     * Atlas 3.1: the fact block of the CHAT's stable prefix. The chat prompt carries the personal background next to
     * the facts, so with user-model on a fact the background already says is left out here; every other consumer
     * asks {@link #renderPromptBlock} and gets every fact. Off: the same dump as {@link #renderPromptBlock}.
     */
    public String renderChatPromptBlock(UUID userId) {
        var picture = atlas.userModel() ? userModel.getIfAvailable() : null;
        return picture == null ? renderPromptBlock(userId, gate.always()) : picture.compactBlock(userId, true);
    }

    /**
     * Atlas 4.2 (sensitivity-gate): the facts the question's areas open beyond the chat's shared block, for a chat
     * without the picture (the picture's detail carries them itself). „” while the gate is off.
     */
    public String renderOpenedFacts(UUID userId, OpenAreas areas) {
        OpenAreas always = gate.always();
        if (always.all()) {
            return "";
        }
        String lines = topFactsForPrompt(userId).stream().filter(fact -> !always.allows(fact) && areas.allows(fact))
                .map(fact -> "- (" + categoryLabel(fact.getCategory()) + ") " + fact.getFactText() + "\n")
                .collect(java.util.stream.Collectors.joining());
        return lines.isEmpty() ? "" : OPENED_HEADER + lines;
    }

    /**
     * Atlas 3.1 (mezo-r36n9.485.27): everything one chat turn needs from the picture, composed once — {@code null}
     * while user-model is off (the caller then asks {@link #renderChatPromptBlock} for the dump).
     */
    public io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService.TurnPicture turnPicture(
            UUID userId, String question, OpenAreas areas) {
        var picture = atlas.userModel() ? userModel.getIfAvailable() : null;
        return picture == null ? null : picture.forTurn(userId, question, areas);
    }

    public io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService.TurnPicture turnPicture(
            UUID userId, String question) {
        return turnPicture(userId, question, gate.forQuestion(userId, null, question));
    }

    /** Atlas 3.1: every current, prompt-enabled fact, strongest first — the picture's fact input (never the picture). */
    public List<KnowledgeFactEntity> rankedPromptFacts(UUID userId) {
        return topFactsForPrompt(userId);
    }

    /** The category as a prompt line prints it. */
    public static String categoryLabel(String category) {
        return CATEGORY_LABELS.getOrDefault(category, category == null ? "" : category);
    }

    private List<KnowledgeFactEntity> topFactsForPrompt(UUID userId) {
        Map<UUID, Integer> cited = citedWeeks(userId);
        Comparator<KnowledgeFactEntity> order = Comparator
                .comparingInt(KnowledgeFactEntity::getReinforcementCount).reversed()
                .thenComparing(Comparator.comparingInt(
                        (KnowledgeFactEntity fact) -> cited == null ? 0 : cited.getOrDefault(fact.getId(), 0)).reversed())
                .thenComparing(Comparator.comparing(
                        KnowledgeFactEntity::getCreatedAt, Comparator.reverseOrder()))
                // a full tie must not depend on the read order: the block would change between two turns
                .thenComparing(KnowledgeFactEntity::getId);
        List<KnowledgeFactEntity> all = repository
                .findByCreatedByAndIncludeInPromptTrueAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(
                        userId, Pageable.unpaged())
                .stream()
                .filter(currentFactRule::passes) // Atlas 1.2: a historical fact is not presented as current
                .sorted(order)
                .toList();
        int cap = properties.facts().promptCap();
        if (all.size() > cap) {
            log.warn("knowledge_fact prompt-cap trimmed the block: {} enabled facts, cap {} — "
                    + "consolidation is due (facts-always delta, mezo-d6ivw.8)", all.size(), cap);
            return all.subList(0, cap);
        }
        return all;
    }

    /**
     * The V3.3 acknowledgment block: pattern-facts promoted in the last {@code pattern-ack-days},
     * so the companion can say "ezt megtanultam rólad" on the next conversation; "" when none.
     */
    public String renderNewPatternFactsBlock(UUID userId) {
        int ackDays = properties.facts().patternAckDays();
        if (ackDays == 0) {
            return "";
        }
        // include_in_prompt is the user's kill-switch for EVERY injection channel — a toggled-off
        // fact must never be announced either (review finding)
        List<KnowledgeFactEntity> fresh = repository
                .findByCreatedByAndSourceAndIncludeInPromptTrueAndCreatedAtGreaterThanEqualAndDeletedFalseOrderByCreatedAtDesc(
                        userId, KnowledgeFactEntity.SOURCE_PATTERN,
                        Instant.now().minus(ackDays, ChronoUnit.DAYS));
        fresh = currentFactRule.keepCurrent(fresh); // Atlas 1.2
        fresh = fresh.stream().filter(gate.proactive()::allows).toList(); // Atlas 4.2: Atlas brings these up itself
        if (fresh.isEmpty()) {
            return "";
        }
        StringBuilder block = new StringBuilder(NEW_PATTERN_FACTS_HEADER);
        for (KnowledgeFactEntity fact : fresh) {
            block.append("- ").append(fact.getFactText()).append('\n');
        }
        return block.toString();
    }

    /**
     * S2 delta (mezo-d6ivw.2, final-review adjudications 2026-09-25): a refuted pattern's
     * promoted fact loses its prompt seat — muted, never deleted, so the Tudástár keeps it
     * visible and re-enableable. Fires the same {@link KnowledgeFactChangedEvent} the manual
     * toggle does, so the graph re-syncs through the one consumer that already reacts to it.
     *
     * <p>Fail-open: called from {@code companion.reflection.service} (the ArchUnit direction lets
     * reflection import companion.service, never the reverse), where a missing/already-gone fact
     * must never abort the caller's refute transaction — it is logged and the call returns.
     */
    @Transactional
    public void muteFromRefutedPattern(UUID userId, UUID factId) {
        KnowledgeFactEntity fact = repository.findByIdAndCreatedByAndDeletedFalse(factId, userId).orElse(null);
        if (fact == null) {
            log.info("Refute-mutes-fact skipped — fact {} of user {} is already gone", factId, userId);
            return;
        }
        fact.mute(KnowledgeFactEntity.MUTED_REFUTED, Instant.now());
        repository.save(fact);
        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, factId));
    }

    /**
     * Atlas 3.2 ({@code background-synthesis}): the NIGHTLY engine's refute — {@link #muteFromRefutedPattern}, except
     * that a fact the owner confirmed himself („Így van”) is left alone: the night's statistics never overrule his
     * word. The pattern still turns refuted; only the fact keeps its seat. Switch off: the plain mute, as before.
     */
    @Transactional
    public void muteFromEngineRefute(UUID userId, UUID factId) {
        if (atlas.backgroundSynthesis()) {
            KnowledgeFactEntity fact = repository.findByIdAndCreatedByAndDeletedFalse(factId, userId).orElse(null);
            if (fact != null && fact.getOwnerConfirmedAt() != null) {
                log.info("Engine refute leaves fact {} of user {} in place — the owner confirmed it", factId, userId);
                return;
            }
        }
        muteFromRefutedPattern(userId, factId);
    }

    /**
     * S7 (mezo-d6ivw.7): the user's own explanation on a csapatfal ügy, remembered as a fact
     * owned by the ügy's character — in every prompt (chat, proactive, csapatfal) from now on.
     * Same precedent as {@code QuestionAnswerService}: the user said it, so no Tudástár accept
     * step. Publishes {@link KnowledgeFactChangedEvent} so the graph syncs through its one
     * consumer.
     *
     * <p>{@code REQUIRES_NEW} (mezo-d6ivw.11): the caller ({@code TeamChatReplyService.commit})
     * holds the ügy's row lock and writes the REPLY line in its own transaction — a failed capture
     * must not mark THAT transaction rollback-only and take the user's answer down with it. The
     * caller catches the failure and degrades to a plain answer.
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public UUID captureFromTeamChat(UUID userId, String text, String owner, UUID lineId, UUID threadId) {
        KnowledgeFactEntity fact = new KnowledgeFactEntity();
        fact.setCreatedBy(userId);
        fact.setFactText(text);
        fact.setOwner(FactOwner.OWNERS.contains(owner) ? owner : "mezo");
        fact.setCategory(CATEGORY_BY_OWNER.getOrDefault(fact.getOwner(), "life"));
        fact.setSource(KnowledgeFactEntity.SOURCE_TEAM_CHAT);
        fact.setValidFrom(ownerToday.today()); // Atlas 1.2
        fact.setLastReinforcedAt(Instant.now());
        fact.setProvenance(MemoryProvenanceEnvelope.teamChat(lineId, threadId));
        KnowledgeFactEntity saved = repository.saveAndFlush(fact);
        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, saved.getId()));
        return saved.getId();
    }

    /** S7 (mezo-d6ivw.7): undo / "Nem, figyelj rá" on a captured csapatfal fact — the S2
     *  mute-not-delete idiom, fail-open on an unknown id. S6: it is the USER's own act, so the
     *  hub says "te hallgattattad el", never the refute reason. */
    @Transactional
    public void muteFromTeamChat(UUID userId, UUID factId) {
        KnowledgeFactEntity fact = repository.findByIdAndCreatedByAndDeletedFalse(factId, userId).orElse(null);
        if (fact == null) {
            log.info("Team-chat mute skipped — fact {} of user {} is already gone", factId, userId);
            return;
        }
        fact.mute(KnowledgeFactEntity.MUTED_USER, Instant.now());
        repository.save(fact);
        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, factId));
    }

    /**
     * S7 (mezo-d6ivw.7): the csapatfal knowledge block — active, in-prompt, non-superseded facts
     * of the given owners, strongest first, rendered as plain sentences (no category label —
     * the character voice supplies its own framing).
     */
    @Transactional(readOnly = true)
    public List<String> promptFactsForOwners(UUID userId, List<String> owners, int limit) {
        return repository
                .findByCreatedByAndOwnerInAndIncludeInPromptTrueAndSupersededByIsNullAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(
                        userId, owners, PageRequest.of(0, limit))
                .stream()
                .filter(currentFactRule::passes) // Atlas 1.2
                .map(KnowledgeFactEntity::getFactText)
                .toList();
    }

    /**
     * S7 (mezo-d6ivw.7): the subset of {@code factIds} that still exist and are still in the
     * prompt (not deleted, not muted in the Tudástár) — a remembered csapatfal exception is only
     * live while its fact is. Read-only; unknown or foreign ids are simply absent.
     */
    @Transactional(readOnly = true)
    public Set<UUID> liveInPrompt(UUID userId, Collection<UUID> factIds) {
        if (factIds == null || factIds.isEmpty()) {
            return Set.of();
        }
        return repository.findByIdInAndCreatedByAndIncludeInPromptTrueAndDeletedFalse(factIds, userId).stream()
                .filter(currentFactRule::passes) // Atlas 1.2
                .map(KnowledgeFactEntity::getId)
                .collect(Collectors.toUnmodifiableSet());
    }

    /**
     * mezo-d6ivw.11: the fact's current text while it is live in the prompt (not deleted, not
     * muted) — empty otherwise. The csapatfal exception mirror's read: an exception follows its
     * fact's use-toggle and its edited text.
     */
    @Transactional(readOnly = true)
    public Optional<String> liveText(UUID userId, UUID factId) {
        return repository.findByIdAndCreatedByAndDeletedFalse(factId, userId)
                .filter(KnowledgeFactEntity::isIncludeInPrompt)
                .filter(currentFactRule::passes) // Atlas 1.2
                .map(KnowledgeFactEntity::getFactText);
    }

    private KnowledgeFactEntity getOwned(UUID userId, UUID factId) {
        return repository.findByIdAndCreatedByAndDeletedFalse(factId, userId)
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }
}
