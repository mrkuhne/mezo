package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.appnotification.domain.AppNotificationKind;
import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationEmitter;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CharacterPromptSource;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.feedback.entity.MessageFeedbackEntity;
import io.mrkuhne.mezo.feature.companion.feedback.repository.MessageFeedbackRepository;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextBlock;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.proactive.config.ProactiveProperties;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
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
 * P1 prediction generator (spec §5): PURE-CODE gather (V0.3 snapshot for next-week context +
 * facts + numbered CONFIRMED-pattern candidates + the fixed metric catalog) → ONE SMART-tier
 * call with a strict-JSON contract {@code {predictions:[{title, basis, patternIndex, metricKey,
 * expectedDirection}]}}. The model only SELECTS (pattern by index, metric + direction from the
 * offered lists); validity windows are CODE-set, {@code confidence} is COPIED from the grounding
 * pattern (null = „tanulom" — never invented). No CONFIRMED patterns ⇒ NO rows (the grounding
 * gate); a row with an unvalidatable metric/direction is dropped. Existing week ⇒ empty (idempotent).
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class PredictionGenerator {

    /** Prompt prefix the fake dispatches on — MIRRORED as a literal in FakeCompanionLlm. */
    public static final String PREDICTION_MARKER = "HETI-PREDIKCIO-FELADAT";

    private static final Set<String> VALID_METRICS = Set.of(
            PredictionEntity.METRIC_WEIGHT_TREND,
            PredictionEntity.METRIC_SLEEP_AVG,
            PredictionEntity.METRIC_TRAINING_VOLUME);

    /** mezo-r36n9.457: how many rated weekly predictions the VISSZAJELZÉS block lists. */
    static final int FEEDBACK_LINES = 8;

    private static final String PROMPT = PREDICTION_MARKER + "\n"
            + "Készíts a most kezdődő hétre 1-3 magyar heti jóslatot {{NÉV}} számára, KIZÁRÓLAG a megadott "
            + "megerősített mintákból és a jelen kontextusból. Minden jóslat egy MINTA-JELÖLThöz kötődik "
            + "(patternIndex), egy METRIKA-KATALÓGUS elemhez (metricKey), és egy SZÁMOT állít a hét értékéről: "
            + "targetOp (lt = alatta marad, gt = fölötte lesz) és targetValue (a határ). Metrikánként legfeljebb "
            + "egy jóslat; csak olyan metrikára, amelynek van MÚLT HÉT értéke. A határ a MÚLT HÉT értékéhez "
            + "közel legyen, hogy a kimenet valóban kétesélyes; magától értetődő állítás tilos. A cím egy rövid "
            + "mondat, amely kimondja a számot (például „A heti alvásátlagod 7 óra fölött lesz”). Ha van "
            + "VISSZAJELZÉS: hajolj a hasznosnak jelölt témák felé, a nem hasznosnak jelölteket ne ismételd. "
            + "Adatot kitalálni tilos; gyógyszer adagolására vonatkozó változtatást SOHA ne javasolj. "
            + "Válaszolj KIZÁRÓLAG szigorú JSON-nal: "
            + "{\"predictions\": [{\"title\": \"rövid állítás a számmal\", \"basis\": \"indoklás\", "
            + "\"patternIndex\": a MINTA-JELÖLT sorszáma, \"metricKey\": a katalógusból, "
            + "\"targetOp\": \"lt|gt\", \"targetValue\": szám}]}";

    private final PredictionRepository predictionRepository;
    /** Atlas 4.2 (sensitivity-gate): what a message Atlas starts may carry. */
    private final SensitivityGate gate;
    private final PatternRepository patternRepository;
    private final ContextSnapshotAssembler contextSnapshotAssembler;
    private final KnowledgeFactService knowledgeFactService;
    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder llmCallContextHolder;
    private final ObjectMapper objectMapper;
    private final ProactiveProperties properties;
    private final AppNotificationEmitter appNotificationEmitter;
    private final MetricWindowEvaluator metricWindowEvaluator;
    private final MessageFeedbackRepository messageFeedbackRepository;
    /** mezo-1gim.8 — the [Karakter] dossier block; absent (null) unless CHARACTER_SWITCH + COMPANION_SWITCH are both on. */
    private final ObjectProvider<CharacterPromptSource> characterPromptSource;
    private final PromptPersona promptPersona;
    /** Memória mindenhol S9 (mezo-eq85.9): same lazy idiom as the [Karakter] dossier's {@code
     *  ObjectProvider} above — see {@code MemoirGenerator#memoryContextBlock}'s javadoc for the
     *  rationale. */
    private final ObjectProvider<MemoryContextBlock> memoryContextBlock;
    private final MemoryFence fence;

    /** mezo-eq85.9: this generator's own LLM-call feature/operation, used BOTH for the top-level
     *  {@code completeSmart} call in {@link #generate} AND (via {@link LlmCallContext#feature()})
     *  for the memory-retrieval audit row in {@link #memoryBlock} — the Task-8 single-constant
     *  guard (see {@code MemoirGenerator#CONTEXT}), so the two labels cannot drift apart.
     *  {@code proactive_prediction} sits on {@code mezo.llm-log.budget.throttled-features}. */
    private static final LlmCallContext CONTEXT = LlmCallContext.of(AiFeature.PREDICTION);

    public record PredictionGather(String payload, List<PatternEntity> candidates) {
    }

    /** {@code targetValue} is whatever the model sent (a number, or a string such as „7,0”) — parsed in code. */
    record ParsedPrediction(String title, String basis, Integer patternIndex,
                            String metricKey, String targetOp, Object targetValue) {
    }

    record ParsedPredictions(List<ParsedPrediction> predictions) {
    }

    @Transactional
    public List<PredictionEntity> generate(UUID userId, LocalDate weekStart) {
        if (predictionRepository.existsByCreatedByAndWeekStartAndExpertKeyIsNullAndTargetValueIsNotNull(userId, weekStart)) {
            return List.of();
        }
        PredictionGather gather = gather(userId, weekStart);
        if (gather == null) {
            log.debug("No confirmed patterns for {} — no predictions for week {}", userId, weekStart);
            return List.of();
        }
        String answer = llmCallContextHolder.runWith(CONTEXT,
                () -> companionLlm.completeSmart(promptPersona.render(userId, PROMPT), gate.startedByAtlas(gather.payload())));
        ParsedPredictions parsed = parse(answer);
        if (parsed == null || parsed.predictions() == null) {
            log.warn("Unusable prediction answer for {} week {} — no rows", userId, weekStart);
            return List.of();
        }
        List<PredictionEntity> saved = new ArrayList<>();
        Set<String> usedMetrics = new java.util.HashSet<>();
        for (ParsedPrediction p : parsed.predictions()) {
            if (saved.size() >= properties.prediction().maxPerWeek()) {
                break;
            }
            if (p == null || isBlank(p.title()) || isBlank(p.basis())) {
                continue;
            }
            if (!VALID_METRICS.contains(p.metricKey()) || usedMetrics.contains(p.metricKey())) {
                continue;   // unvalidatable = fiction — drop the row (§9 decision v); one per metric (mezo-r36n9.457)
            }
            BigDecimal target = parseNumber(p.targetValue());
            BigDecimal baseline = lastWeek(userId, p.metricKey(), weekStart);
            if (!WeeklyPredictionGuard.accept(p.metricKey(), p.targetOp(), target, baseline)) {
                continue;   // not a real, open number-based claim — dropped (mezo-r36n9.457)
            }
            usedMetrics.add(p.metricKey());
            PredictionEntity e = new PredictionEntity();
            e.setCreatedBy(userId);
            e.setWeekStart(weekStart);
            e.setTitle(p.title().strip());
            e.setBasis(p.basis().strip());
            e.setConfidence(resolveConfidence(p.patternIndex(), gather.candidates()));
            e.setSourcePatternId(resolveSourcePatternId(p.patternIndex(), gather.candidates()));
            e.setMetricKey(p.metricKey());
            e.setTargetOp(p.targetOp());
            e.setTargetValue(target.setScale(2, java.math.RoundingMode.HALF_UP));
            e.setBaselineValue(baseline.setScale(2, java.math.RoundingMode.HALF_UP));
            e.setExpectedDirection(PredictionEntity.OP_GT.equals(p.targetOp())
                    ? PredictionEntity.DIRECTION_UP : PredictionEntity.DIRECTION_DOWN);
            e.setValidFrom(weekStart);
            e.setValidTo(weekStart.plusDays(6));
            e.setStatus(PredictionEntity.STATUS_PENDING);
            e.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
            saved.add(predictionRepository.saveAndFlush(e));
            PredictionEntity savedRow = saved.get(saved.size() - 1);
            appNotificationEmitter.emit(userId, AppNotificationKind.PREDICTION_NEW,
                    "Új előrejelzés készült",
                    gate.notice(savedRow.getTitle(), SensitivityGate.OPEN_APP),
                    AppNotificationKind.PREDICTION_NEW.deeplink(), savedRow.getId(),
                    "prediction_new:" + savedRow.getId());
        }
        return saved;
    }

    /** PURE-CODE payload; null when the user has no CONFIRMED patterns (the grounding gate). */
    public PredictionGather gather(UUID userId, LocalDate weekStart) {
        List<PatternEntity> confirmed = patternRepository
                .findByCreatedByAndStatusAndDeletedFalseOrderByLastDetectedAtDesc(
                        userId, PatternEntity.STATUS_CONFIRMED);
        if (confirmed.isEmpty()) {
            return null;
        }
        StringBuilder payload = new StringBuilder(contextSnapshotAssembler.render(AiFeature.PREDICTION, userId,
                weekStart));
        payload.append(knowledgeFactService.renderPromptBlock(userId));
        // Memória mindenhol S9 (mezo-eq85.9): the CONFIRMED-pattern candidates' own titles ARE the
        // memory query — the same shape as WeeklySuggestionGenerator's query, applied to this
        // generator's one real candidate list.
        String memoryQuery = confirmed.stream().map(PatternEntity::getTitle)
                .collect(Collectors.joining("; "));
        MemoryContextBlock.Rendered mem = memoryBlock(userId, weekStart, memoryQuery, CONTEXT.operation(), null);
        payload.append(mem.block());
        payload.append(characterBlock(userId));
        payload.append("\n\nMINTA-JELÖLTEK (a patternIndex ezekre mutat):\n");
        for (int i = 0; i < confirmed.size(); i++) {
            PatternEntity p = confirmed.get(i);
            payload.append(i).append(": ").append(p.getTitle())
                    .append(" (r=").append(p.getR())
                    .append(", n=").append(p.getN())
                    .append(", konfidencia=").append(p.getConfidence()).append(")\n");
        }
        payload.append("\nMETRIKA-KATALÓGUS: ")
                .append(PredictionEntity.METRIC_WEIGHT_TREND).append(" | ")
                .append(PredictionEntity.METRIC_SLEEP_AVG).append(" | ")
                .append(PredictionEntity.METRIC_TRAINING_VOLUME);
        payload.append("\nMŰVELETEK: lt | gt");
        payload.append("\n\nMÚLT HÉT (a hét előtti hétfő–vasárnap):\n");
        for (String metric : List.of(PredictionEntity.METRIC_SLEEP_AVG, PredictionEntity.METRIC_TRAINING_VOLUME,
                PredictionEntity.METRIC_WEIGHT_TREND)) {
            BigDecimal v = lastWeek(userId, metric, weekStart);
            payload.append(metric).append(": ")
                    .append(v == null ? "nincs adat" : plainValue(metric, v) + " " + unit(metric))
                    .append("\n");
        }
        payload.append(feedbackBlock(userId));
        return new PredictionGather(payload.toString(), confirmed);
    }

    /** mezo-r36n9.457: the metric's value over the week before {@code weekStart}; null = too thin to predict on. */
    private BigDecimal lastWeek(UUID userId, String metric, LocalDate weekStart) {
        return metricWindowEvaluator.windowValue(userId, metric, weekStart.minusDays(7), weekStart.minusDays(1));
    }

    /** Workouts as a whole number, averages with one decimal. */
    private static String plainValue(String metric, BigDecimal v) {
        return PredictionEntity.METRIC_TRAINING_VOLUME.equals(metric)
                ? v.setScale(0, java.math.RoundingMode.HALF_UP).toPlainString()
                : v.setScale(1, java.math.RoundingMode.HALF_UP).toPlainString();
    }

    private static String unit(String metric) {
        return switch (metric) {
            case PredictionEntity.METRIC_SLEEP_AVG -> "óra (heti átlag)";
            case PredictionEntity.METRIC_TRAINING_VOLUME -> "edzésnap (terem vagy sport)";
            default -> "kg (heti átlag)";
        };
    }

    /**
     * mezo-r36n9.457: the VISSZAJELZÉS block — his „Hasznos volt?” answers on the last {@value #FEEDBACK_LINES} rated
     * number-based weekly predictions, newest first; "" when he rated none.
     */
    private String feedbackBlock(UUID userId) {
        List<PredictionEntity> resolved = predictionRepository
                .findByCreatedByAndExpertKeyIsNullAndTargetValueIsNotNullAndStatusInOrderByResolvedAtDesc(userId,
                        List.of(PredictionEntity.STATUS_VALIDATED, PredictionEntity.STATUS_MISSED));
        if (resolved.isEmpty()) {
            return "";
        }
        java.util.Map<UUID, String> verdicts = messageFeedbackRepository
                .findByCreatedByAndArtifactKindAndArtifactIdInAndDeletedFalse(userId, MessageFeedbackEntity.KIND_PREDICTION,
                        resolved.stream().map(PredictionEntity::getId).toList())
                .stream().collect(Collectors.toMap(MessageFeedbackEntity::getArtifactId, MessageFeedbackEntity::getVerdict, (a, b) -> a));
        StringBuilder out = new StringBuilder();
        int n = 0;
        for (PredictionEntity p : resolved) {
            String v = verdicts.get(p.getId());
            if (v == null || !(v.equals("up") || v.equals("down"))) {
                continue;
            }
            out.append("- ").append(p.getTitle()).append(" (").append(p.getMetricKey()).append("; ")
                    .append(PredictionEntity.STATUS_VALIDATED.equals(p.getStatus()) ? "bejött" : "nem jött be").append("; ")
                    .append(v.equals("up") ? "hasznos" : "nem hasznos").append(")\n");
            if (++n >= FEEDBACK_LINES) {
                break;
            }
        }
        return n == 0 ? "" : "\nVISSZAJELZÉS (a „Hasznos volt?” válaszai):\n" + out;
    }

    /** A model number: a JSON number, or a string with a decimal point or comma; anything else → null. */
    static BigDecimal parseNumber(Object raw) {
        if (raw instanceof Number n) {
            return new BigDecimal(n.toString());
        }
        if (raw instanceof String s) {
            try {
                return new BigDecimal(s.strip().replace(',', '.'));
            } catch (NumberFormatException e) {
                return null;
            }
        }
        return null;
    }

    /** COPY the grounding pattern's confidence; out-of-range index ⇒ null (never invented). */
    private BigDecimal resolveConfidence(Integer index, List<PatternEntity> candidates) {
        if (index == null || index < 0 || index >= candidates.size()) {
            return null;
        }
        return candidates.get(index).getConfidence();
    }

    /** S2 (mezo-tk88.2): same index resolution as resolveConfidence — the grounding made queryable. */
    private UUID resolveSourcePatternId(Integer index, List<PatternEntity> candidates) {
        if (index == null || index < 0 || index >= candidates.size()) {
            return null;
        }
        return candidates.get(index).getId();
    }

    /**
     * Memória mindenhol S9 (mezo-eq85.9): the {@code [Hosszú távú memória]} block for the
     * prediction's own gather — {@code PREDICTION_EVIDENCE}/{@code deep=false} (this is a
     * latency-gated call, unlike diagnosis's offline deep pass); same fail-open idiom as {@code
     * MemoirGenerator#memoryBlock}. Deviation from the plan (task-9 codebase notes): appends only
     * the rendered block text — no refs, no candidate-list entry — because {@code
     * PredictionGather.candidates()}'s INDEX is the model's {@code patternIndex} contract; a
     * memory entry there would corrupt {@link #resolveSourcePatternId}.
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

    /** mezo-1gim.8: the [Karakter] dossier's contribution — "" when the bean is absent (either
     *  switch off) or the dossier has nothing worth injecting. */
    private String characterBlock(UUID userId) {
        CharacterPromptSource source = characterPromptSource.getIfAvailable();
        return source == null ? "" : fence.wrap("Karakter", source.render(userId, gate.proactive()));
    }

    private ParsedPredictions parse(String answer) {
        if (answer == null) {
            return null;
        }
        int start = answer.indexOf('{');
        int end = answer.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return null;
        }
        try {
            return objectMapper.readValue(answer.substring(start, end + 1), ParsedPredictions.class);
        } catch (Exception e) {
            log.warn("Prediction answer failed to parse: {}", AnswerLog.failure(e));
            return null;
        }
    }

    private boolean isBlank(String s) {
        return s == null || s.isBlank();
    }
}
