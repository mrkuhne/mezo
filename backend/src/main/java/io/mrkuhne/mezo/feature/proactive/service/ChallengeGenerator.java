package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.appnotification.domain.AppNotificationKind;
import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationEmitter;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextBlock;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.medication.service.MedicationCycleService;
import io.mrkuhne.mezo.feature.proactive.config.ProactiveProperties;
import io.mrkuhne.mezo.feature.proactive.entity.ChallengeEntity;
import io.mrkuhne.mezo.feature.proactive.entity.ChallengeRefsEnvelope;
import io.mrkuhne.mezo.feature.proactive.repository.ChallengeRepository;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;

/**
 * Workout micro-challenge proposal (proactive, bd mezo-hbwi): the prediction-generator idiom —
 * PURE-CODE gather (V0.3 snapshot + facts + per-exercise history with logged-set PR + numbered
 * CONFIRMED-pattern candidates) → ONE SMART-tier call answering strict-JSON
 * {@code {challenges:[{exerciseIndex, type, targetWeightKg, targetReps, targetSets, targetRir,
 * risk, why, glory, refIndexes, patternIndex}]}}. Each proposal binds ONE template exercise to ONE
 * type; the code drops any proposal missing its type's required target field (unevaluatable = drop),
 * copies confidence from the selected pattern (never fabricated) and resolves refs by index
 * (bounds-checked). Idempotent per (user, template session, date); [] on a past/future date, no
 * exercise history (the grounding gate), or an unusable answer.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class ChallengeGenerator {

    /** Prompt prefix the fake dispatches on — MIRRORED as a literal in FakeCompanionLlm. */
    public static final String CHALLENGE_MARKER = "EDZES-KIHIVAS-FELADAT";

    private static final Set<String> VALID_TYPES = Set.of(
            ChallengeEntity.TYPE_PR, ChallengeEntity.TYPE_DEPTH, ChallengeEntity.TYPE_VOLUME);

    private static final String PROMPT = CHALLENGE_MARKER + "\n"
            + "Javasolj 1-3 magyar MIKRO-KIHÍVÁST {{NÉV}} mai edzésére, KIZÁRÓLAG a megadott GYAKORLATOK "
            + "és kontextus alapján. Minden kihívás EGY gyakorlathoz kötődik (exerciseIndex) és EGY "
            + "típushoz: PR (targetWeightKg + targetReps kell), Depth (targetRir kell), Volume "
            + "(targetSets kell). Adatot kitalálni tilos; gyógyszer-adagolást SOHA ne javasolj. "
            + "Válaszolj KIZÁRÓLAG szigorú JSON-nal: {\"challenges\":[{\"exerciseIndex\":szám,"
            + "\"type\":\"PR|Depth|Volume\",\"targetWeightKg\":szám|null,\"targetReps\":szám|null,"
            + "\"targetSets\":szám|null,\"targetRir\":szám|null,\"risk\":\"low|mid\",\"why\":\"indok\","
            + "\"glory\":\"jutalom\",\"refIndexes\":[a HIVATKOZÁS-JELÖLTEK sorszámai],"
            + "\"patternIndex\":a MINTA-JELÖLT sorszáma vagy null}]}";

    private final ChallengeRepository challengeRepository;
    /** Atlas 4.2 (sensitivity-gate): what a message Atlas starts may carry. */
    private final SensitivityGate gate;
    private final ExerciseRepository exerciseRepository;
    private final ExerciseSetRepository exerciseSetRepository;
    private final PatternRepository patternRepository;
    private final ContextSnapshotAssembler contextSnapshotAssembler;
    private final KnowledgeFactService knowledgeFactService;
    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder llmCallContextHolder;
    private final ObjectMapper objectMapper;
    private final ProactiveProperties properties;
    private final AppNotificationEmitter appNotificationEmitter;
    private final PromptPersona promptPersona;
    /** Memória mindenhol S9 (mezo-eq85.9): same lazy idiom as {@code MemoirGenerator
     *  #memoryContextBlock}. */
    private final ObjectProvider<MemoryContextBlock> memoryContextBlock;

    /** mezo-eq85.9: this generator's own LLM-call feature/operation, shared with the
     *  memory-retrieval audit row in {@link #memoryBlock} — the Task-8 single-constant guard.
     *  {@code proactive_challenge} sits on {@code mezo.llm-log.budget.throttled-features}. */
    private static final LlmCallContext CONTEXT = LlmCallContext.of(AiFeature.CHALLENGE);

    record ExerciseCandidate(ExerciseEntity exercise, int maxWeightPr, int loggedSetCount) {
    }

    record Gather(String payload, List<ExerciseCandidate> exercises,
                  List<PatternEntity> patterns, List<ChallengeRefsEnvelope.Ref> refCandidates) {
    }

    record ParsedChallenge(Integer exerciseIndex, String type, BigDecimal targetWeightKg,
                           Integer targetReps, Integer targetSets, Integer targetRir, String risk,
                           String why, String glory, List<Integer> refIndexes, Integer patternIndex) {
    }

    record ParsedChallenges(List<ParsedChallenge> challenges) {
    }

    @Transactional
    public List<ChallengeEntity> generate(UUID userId, UUID templateSessionId, LocalDate date) {
        // mezo-ned9: ONE owner-local day for the whole path — the gate, the persisted workoutDate
        // and the snapshot `date` threaded into gather() below are all this same day. A default-zone
        // gate here (UTC on CI/containers) would let a challenge be stamped with a day the payload
        // never described. ProactiveChallengeService + OverloadChallengeGenerator gate identically.
        if (!date.equals(LocalDate.now(MedicationCycleService.MEDICATION_ZONE))) {
            return List.of();   // past/future never generate
        }
        List<ChallengeEntity> existing = challengeRepository
                .findByCreatedByAndTemplateSessionIdAndWorkoutDateOrderByGeneratedAtAsc(
                        userId, templateSessionId, date);
        if (!existing.isEmpty()) {
            return existing;    // idempotent, NO LLM call
        }
        Gather gather = gather(userId, templateSessionId, date);
        if (gather == null) {
            log.debug("No exercise history for {} / {} — no challenges", userId, templateSessionId);
            return List.of();   // grounding gate
        }
        String answer = llmCallContextHolder.runWith(CONTEXT,
                () -> companionLlm.completeSmart(promptPersona.render(userId, PROMPT), gate.startedByAtlas(gather.payload())));
        ParsedChallenges parsed = parse(answer);
        if (parsed == null || parsed.challenges() == null) {
            log.warn("Unusable challenge answer for {} / {} — no rows", userId, templateSessionId);
            return List.of();
        }
        List<ChallengeEntity> saved = new ArrayList<>();
        for (ParsedChallenge p : parsed.challenges()) {
            if (saved.size() >= properties.challenge().maxPerWorkout()) {
                break;
            }
            ChallengeEntity e = build(userId, templateSessionId, date, p, gather);
            if (e != null) {
                saved.add(challengeRepository.saveAndFlush(e));
                ChallengeEntity savedRow = saved.get(saved.size() - 1);
                appNotificationEmitter.emit(userId, AppNotificationKind.CHALLENGE_EVENT,
                        "Új kihívás a mai edzéshez",
                        savedRow.getTitle(),
                        AppNotificationKind.CHALLENGE_EVENT.deeplink(), savedRow.getId(),
                        "challenge_proposed:" + savedRow.getId());
            }
        }
        return saved;
    }

    /**
     * null when no template exercise has logged-set history (the grounding gate).
     *
     * <p>mezo-ned9: {@code date} is the workout day the challenge will be STAMPED with, and it is
     * the day the snapshot is rendered for — one derivation, so the payload always describes the
     * very session the challenge is written against. {@code generate} has already pinned it to
     * the owner-local today.
     */
    Gather gather(UUID userId, UUID templateSessionId, LocalDate date) {
        List<ExerciseEntity> exercises = exerciseRepository
                .findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(userId, List.of(templateSessionId));
        // Identity-based history (mezo-q7o6): a fresh custom (saját) template's rows carry no
        // sets of their own, so grounding is resolved across ALL exercise rows sharing the
        // identity (catalog id, else exact name; soft-deleted day-edit rows included) — the
        // ExerciseRecordService idiom. Row-only history left first-ever saját sessions
        // permanently challenge-less.
        Map<UUID, ExerciseRepository.ExerciseIdentityRow> identityById = exerciseRepository
                .findIdentityRowsIncludingDeleted(userId).stream()
                .collect(Collectors.toMap(ExerciseRepository.ExerciseIdentityRow::getId, r -> r));
        Map<String, List<ExerciseSetEntity>> setsByIdentity = new HashMap<>();
        for (ExerciseSetEntity set : exerciseSetRepository.findByCreatedByAndRepsNotNull(userId)) {
            if (set.isSkipped()) {
                continue;
            }
            ExerciseRepository.ExerciseIdentityRow row = identityById.get(set.getExerciseId());
            if (row == null) {
                continue;
            }
            setsByIdentity.computeIfAbsent(identityKey(row.getCatalogId(), row.getName()),
                    k -> new ArrayList<>()).add(set);
        }
        List<ExerciseCandidate> candidates = new ArrayList<>();
        for (ExerciseEntity ex : exercises) {
            List<ExerciseSetEntity> logged = setsByIdentity.getOrDefault(
                    identityKey(ex.getCatalogId(), ex.getName()), List.of());
            if (logged.isEmpty()) {
                continue;   // no history under this identity anywhere — drop
            }
            int maxPr = logged.stream().map(ExerciseSetEntity::getWeightKg)
                    .filter(w -> w != null).map(BigDecimal::intValue).reduce(0, Integer::max);
            candidates.add(new ExerciseCandidate(ex, maxPr, logged.size()));
        }
        if (candidates.isEmpty()) {
            return null;
        }
        List<PatternEntity> patterns = patternRepository
                .findByCreatedByAndStatusAndDeletedFalseOrderByLastDetectedAtDesc(
                        userId, PatternEntity.STATUS_CONFIRMED);
        List<ChallengeRefsEnvelope.Ref> refCandidates = new ArrayList<>();
        // mezo-ned9: the caller's owner-local workout day — the SAME date the challenge is stamped
        // with, so the snapshot describes exactly that session (see this method's javadoc).
        StringBuilder payload = new StringBuilder(contextSnapshotAssembler.render(AiFeature.CHALLENGE, userId, date));
        payload.append(knowledgeFactService.renderPromptBlock(userId));
        // Memória mindenhol S9 (mezo-eq85.9): the CONFIRMED-pattern candidates' own titles ARE the
        // memory query — same shape as PredictionGenerator's/ExperimentProposalGenerator's.
        String memoryQuery = patterns.stream().map(PatternEntity::getTitle)
                .collect(Collectors.joining("; "));
        MemoryContextBlock.Rendered mem = memoryBlock(userId, date, memoryQuery, CONTEXT.operation(), null);
        payload.append(mem.block());
        payload.append("\n\nGYAKORLATOK (az exerciseIndex ezekre mutat):\n");
        for (int i = 0; i < candidates.size(); i++) {
            ExerciseCandidate c = candidates.get(i);
            payload.append(i).append(": ").append(c.exercise().getName())
                    .append(" (PR≈").append(c.maxWeightPr()).append(" kg, logolt szettek=")
                    .append(c.loggedSetCount()).append(")\n");
            refCandidates.add(new ChallengeRefsEnvelope.Ref("PR",
                    c.exercise().getName() + " PR ≈ " + c.maxWeightPr() + " kg"));
        }
        payload.append("\nHIVATKOZÁS-JELÖLTEK (a refIndexes ezekre mutat):\n");
        for (int i = 0; i < refCandidates.size(); i++) {
            payload.append(i).append(": [").append(refCandidates.get(i).kind()).append("] ")
                    .append(refCandidates.get(i).label()).append("\n");
        }
        payload.append("\nMINTA-JELÖLTEK (a patternIndex ezekre mutat):\n");
        for (int i = 0; i < patterns.size(); i++) {
            payload.append(i).append(": ").append(patterns.get(i).getTitle())
                    .append(" (konfidencia=").append(patterns.get(i).getConfidence()).append(")\n");
        }
        payload.append("\nKIHÍVÁS-TÍPUSOK: PR | Depth | Volume");
        return new Gather(payload.toString(), candidates, patterns, refCandidates);
    }

    /**
     * Memória mindenhol S9 (mezo-eq85.9): the {@code [Hosszú távú memória]} block for this
     * generator's own gather — {@code PREDICTION_EVIDENCE}/{@code deep=false}; same fail-open
     * idiom and "no candidate-list entry" deviation as {@code PredictionGenerator#memoryBlock}
     * (this gather's {@code patterns} index is likewise the model's {@code patternIndex} contract,
     * and {@code exercises}/{@code refCandidates} are equally index-contracted).
     */
    private MemoryContextBlock.Rendered memoryBlock(
            UUID userId, LocalDate asOf, String query, String operation, UUID entityId) {
        MemoryContextBlock block = memoryContextBlock.getIfAvailable();
        if (block == null) {
            return MemoryContextBlock.Rendered.EMPTY;
        }
        return block.render(userId, ConsumerPolicy.PREDICTION_EVIDENCE, query, asOf, false,
                CONTEXT, entityId);
    }

    /** Exercise identity across rows: catalog id, else exact name (ExerciseRecordService idiom). */
    private static String identityKey(UUID catalogId, String name) {
        return catalogId != null ? "c:" + catalogId : "n:" + name;
    }

    private ChallengeEntity build(UUID userId, UUID templateSessionId, LocalDate date,
                                  ParsedChallenge p, Gather gather) {
        if (p == null || p.exerciseIndex() == null
                || p.exerciseIndex() < 0 || p.exerciseIndex() >= gather.exercises().size()) {
            return null;
        }
        if (!VALID_TYPES.contains(p.type())) {
            return null;
        }
        if (isBlank(p.why()) || isBlank(p.glory())) {
            return null;
        }
        // required target fields per type — else unevaluatable (drop)
        boolean ok = switch (p.type()) {
            case ChallengeEntity.TYPE_PR -> p.targetWeightKg() != null && p.targetReps() != null;
            case ChallengeEntity.TYPE_DEPTH -> p.targetRir() != null;
            case ChallengeEntity.TYPE_VOLUME -> p.targetSets() != null;
            default -> false;
        };
        if (!ok) {
            return null;
        }
        ExerciseEntity ex = gather.exercises().get(p.exerciseIndex()).exercise();
        ChallengeEntity e = new ChallengeEntity();
        e.setCreatedBy(userId);
        e.setTemplateSessionId(templateSessionId);
        e.setWorkoutDate(date);
        e.setExerciseId(ex.getId());
        e.setExerciseName(ex.getName());
        e.setType(p.type());
        e.setStatus(ChallengeEntity.STATUS_PROPOSED);
        e.setRisk(ChallengeEntity.RISK_MID.equals(p.risk()) ? ChallengeEntity.RISK_MID : ChallengeEntity.RISK_LOW);
        e.setTargetWeightKg(p.targetWeightKg());
        e.setTargetReps(p.targetReps());
        e.setTargetSets(p.targetSets());
        e.setTargetRir(p.targetRir());
        e.setTitle(deriveTitle(p, ex));
        e.setWhy(p.why().strip());
        e.setGlory(p.glory().strip());
        e.setConfidence(resolveConfidence(p.patternIndex(), gather.patterns()));
        e.setSourcePatternId(resolveSourcePatternId(p.patternIndex(), gather.patterns()));
        e.setRefs(resolveRefs(p.refIndexes(), gather.refCandidates()));
        e.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return e;
    }

    private String deriveTitle(ParsedChallenge p, ExerciseEntity ex) {
        return ex.getName();
    }

    private BigDecimal resolveConfidence(Integer index, List<PatternEntity> patterns) {
        if (index == null || index < 0 || index >= patterns.size()) {
            return null;
        }
        return patterns.get(index).getConfidence();
    }

    /** S2 (mezo-tk88.2): same index resolution as resolveConfidence — the grounding made queryable. */
    private UUID resolveSourcePatternId(Integer index, List<PatternEntity> patterns) {
        if (index == null || index < 0 || index >= patterns.size()) {
            return null;
        }
        return patterns.get(index).getId();
    }

    private ChallengeRefsEnvelope resolveRefs(List<Integer> indexes, List<ChallengeRefsEnvelope.Ref> candidates) {
        List<ChallengeRefsEnvelope.Ref> out = new ArrayList<>();
        Set<Integer> seen = new HashSet<>();
        if (indexes != null) {
            for (Integer i : indexes) {
                if (i != null && i >= 0 && i < candidates.size() && seen.add(i)) {
                    out.add(candidates.get(i));
                }
            }
        }
        return new ChallengeRefsEnvelope(out);
    }

    private ParsedChallenges parse(String answer) {
        if (answer == null) {
            return null;
        }
        int start = answer.indexOf('{');
        int end = answer.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return null;
        }
        try {
            return objectMapper.readValue(answer.substring(start, end + 1), ParsedChallenges.class);
        } catch (Exception e) {
            log.warn("Challenge answer failed to parse: {}", AnswerLog.failure(e));
            return null;
        }
    }

    private boolean isBlank(String s) {
        return s == null || s.isBlank();
    }
}
