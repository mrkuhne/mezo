package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.character.config.SzakertokProperties;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.feature.proactive.service.DailyMetricReader;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentEntity;
import io.mrkuhne.mezo.feature.season.repository.SeasonExperimentRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.json.ModelJson;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

/**
 * Lets one expert offer one experiment and make one prediction (Szakértők, mezo-r36n9.362, builder's call 4): at most
 * one LLM call per kind a day,
 * grounded on the owner's ACTIVE opinions, with a strict-JSON answer that CODE validates — the claim exists and
 * belongs to that expert, the measured value is one he has data for (≥ {@code minCoveredDays} of the last 14 days),
 * the direction is up or down. Anything else is discarded with a WARN and nothing is saved. No notification of any kind.
 *
 * <p>Guards (builder's call 11): no council experiment proposed, running or waiting for his decision; no season
 * experiment running; the last council offer was not dismissed within the last 7 days.
 *
 * <p>The prediction half (S3, builder's call 12): one new prediction a day, at most three pending, the same strict-JSON
 * and code-validation discipline. CODE later judges it ({@link ExpertPredictionJudge}); the AI only words it.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.CHARACTER_SWITCH, FeaturesConfiguration.COMPANION_SWITCH,
        FeaturesConfiguration.PROACTIVE_SWITCH}, havingValue = "true")
public class SzakertokProposer {

    /** Prompt prefix the fake dispatches on — MIRRORED as a literal in FakeCompanionLlm (cycle rule). */
    public static final String EXPERIMENT_MARKER = "SZAKERTOK-KISERLET-FELADAT";

    /** Prompt prefix of the prediction call — MIRRORED as a literal in FakeCompanionLlm (cycle rule). */
    public static final String PREDICTION_MARKER = "SZAKERTOK-JOSLAT-FELADAT";

    static final int MAX_SENTENCE = 140;
    static final int MAX_PENDING_PREDICTIONS = 3;
    static final int MAX_DAY_OFFSET = 7;
    static final int OFFER_QUIET_DAYS = 7;
    static final int TOTAL_DAYS = 14;
    static final int MAX_TITLE = 80;
    static final int MAX_ASK = 60;
    /** The nightly question is about yesterday; without that word it asks the wrong day (mezo-r36n9.573). */
    private static final Pattern ASKS_YESTERDAY =
            Pattern.compile("(?iu)(?<!\\p{L})tegnap(?!\\p{L}).*\\?$");
    private static final int MAX_OPINIONS = 30;

    /** Between the picture of his days and the opinions, one of which the answer must start from. */
    private static final String BACKGROUND = """


            A fenti kép csak háttér: segít olyat választani, ami most illik az életéhez (ne ütközzön betegséggel, úttal,
            futó kísérlettel vagy azzal, amit már mondtatok neki). Kiindulni kizárólag az alábbi VÉLEMÉNYEK egyikéből
            lehet, mérni kizárólag az alábbi MÉRHETŐ ÉRTÉKEK egyikét.

            """;

    private static final LlmCallContext CONTEXT = LlmCallContext.of(AiFeature.EXPERT_EXPERIMENT, "szakertok-experiment", "expert", null);

    private static final String PROMPT = EXPERIMENT_MARKER + "\n"
            + "Te vagy a profilozó csapat egyik szakértőjének a hangja. Javasolj {{NÉV}} számára EGY 14 napos "
            + "kísérletet, KIZÁRÓLAG az alábbi VÉLEMÉNYEK egyikéből kiindulva. A kísérlet egy kis, konkrét szokás, amit "
            + "minden este meg tud csinálni vagy ki tud hagyni; a hatását egy MÉRHETŐ ÉRTÉK-en nézzük, amit a "
            + "listából kell választanod. Számot vagy adatot kitalálni tilos; gyógyszer adagolására vonatkozó "
            + "változtatást SOHA ne javasolj. A kísérletet az a szakértő javasolja, akié a vélemény (expertKey = a "
            + "vélemény szakértője). Válaszolj KIZÁRÓLAG szigorú JSON-nal: {\"claimId\": \"a vélemény azonosítója\", "
            + "\"expertKey\": \"a vélemény szakértője\", \"title\": \"rövid cím, legfeljebb 80 karakter\", "
            + "\"hypothesis\": \"egy mondat: mit várunk és miért\", \"askText\": \"a napi kérdés ‚…tegnap?' "
            + "alakban, legfeljebb 60 karakter\", \"metricKey\": \"a MÉRHETŐ ÉRTÉKEK egyike\", "
            + "\"expectedDirection\": \"up|down\"}";

    private static final LlmCallContext PREDICTION_CONTEXT =
            LlmCallContext.of(AiFeature.EXPERT_PREDICTION, "szakertok-prediction", "expert", null);

    private static final String PREDICTION_PROMPT = PREDICTION_MARKER + "\n"
            + "Te vagy a profilozó csapat egyik szakértőjének a hangja. Fogalmazz meg {{NÉV}} számára EGY rövid, "
            + "később számokkal ellenőrizhető jóslatot, KIZÁRÓLAG az alábbi VÉLEMÉNYEK egyikéből kiindulva. A jóslat "
            + "egy MÉRHETŐ ÉRTÉK-ről szól a következő napokban (legfeljebb 7 nap múlva): kisebb (lt) vagy nagyobb (gt) "
            + "lesz-e egy küszöbnél. Választhatsz hozzá feltételt is a mai napra (egy mérhető érték kisebb vagy "
            + "nagyobb egy küszöbnél); a jóslat csak akkor számít, ha a feltétel bekövetkezett. A küszöböt az "
            + "átlagok közelében válaszd, számot kitalálni tilos; egészségi tanácsot vagy gyógyszeradagolást SOHA "
            + "ne fogalmazz meg. A jóslatot az a szakértő mondja, akié a vélemény (expertKey = a vélemény "
            + "szakértője). Válaszolj KIZÁRÓLAG szigorú JSON-nal: {\"claimId\": \"a vélemény azonosítója\", "
            + "\"expertKey\": \"a vélemény szakértője\", \"sentence\": \"a jóslat egy mondatban, legfeljebb 140 "
            + "karakter\", \"metricKey\": \"a MÉRHETŐ ÉRTÉKEK egyike\", \"targetOp\": \"lt|gt\", "
            + "\"targetValue\": szám, \"dayOffset\": 1-7, \"condition\": null vagy {\"metricKey\": \"...\", "
            + "\"op\": \"lt|gt\", \"value\": szám}}";

    private final ExperimentRepository experiments;
    private final PredictionRepository predictions;
    private final SeasonExperimentRepository seasonExperiments;
    private final CharacterClaimRepository claims;
    private final DailyMetricReader metrics;
    private final CouncilExperimentService council;
    private final SzakertokProperties properties;
    private final CompanionLlm companionLlm;
    private final LearningPauseService learningPause;
    private final ContextSnapshotAssembler snapshots;
    private final LlmCallContextHolder llmCallContextHolder;
    private final PromptPersona promptPersona;
    private final ObjectMapper objectMapper;

    record Parsed(String claimId, String expertKey, String title, String hypothesis, String askText,
                  String metricKey, String expectedDirection) {}

    /** The offer saved today, or empty (a guard held, nothing to ground on, or the answer was not valid). */
    public Optional<ExperimentEntity> proposeExperiment(UUID owner, LocalDate today) {
        if (guardHolds(owner, today)) {
            return Optional.empty();
        }
        List<CharacterClaimEntity> opinions = claims.findByCreatedByAndStatusOrderByConfidenceDesc(owner, "ACTIVE")
                .stream()
                .filter(c -> !Boolean.TRUE.equals(c.getSensitive()) && SzakertokCatalog.shown(c.getProposedBy()))
                .limit(MAX_OPINIONS).toList();
        Map<String, Integer> coverage = coverage(owner, today);
        if (opinions.isEmpty() || coverage.isEmpty()) {
            return Optional.empty();
        }
        String ask = lived(AiFeature.EXPERT_EXPERIMENT, owner, today) + payload(opinions, coverage);
        String answer = llmCallContextHolder.runWith(CONTEXT,
                () -> companionLlm.completeSmart(promptPersona.render(owner, PROMPT), ask));
        Parsed parsed = parse(answer);
        Optional<ExperimentEntity> row = parsed == null ? Optional.empty() : validate(owner, parsed, coverage);
        if (row.isEmpty()) {
            log.warn("Szakértők experiment proposal for {} discarded", owner);
            return Optional.empty();
        }
        return Optional.of(experiments.saveAndFlush(row.get()));
    }

    record ParsedCondition(String metricKey, String op, BigDecimal value) {}

    record ParsedPrediction(String claimId, String expertKey, String sentence, String metricKey, String targetOp,
                            BigDecimal targetValue, Integer dayOffset, ParsedCondition condition) {}

    /** The prediction saved today, or empty (a guard held, nothing to ground on, or the answer was not valid). */
    public Optional<PredictionEntity> proposePrediction(UUID owner, LocalDate today) {
        Instant dayStart = today.atStartOfDay(SzakertokFeedService.ZONE).toInstant();
        if (!predictions.findByCreatedByAndExpertKeyIsNotNullAndGeneratedAtGreaterThanEqualOrderByGeneratedAtDesc(
                owner, dayStart).isEmpty()
                || predictions.countByCreatedByAndExpertKeyIsNotNullAndStatus(owner, PredictionEntity.STATUS_PENDING)
                        >= MAX_PENDING_PREDICTIONS) {
            return Optional.empty();
        }
        List<CharacterClaimEntity> opinions = claims.findByCreatedByAndStatusOrderByConfidenceDesc(owner, "ACTIVE")
                .stream()
                .filter(c -> !Boolean.TRUE.equals(c.getSensitive()) && SzakertokCatalog.shown(c.getProposedBy()))
                .limit(MAX_OPINIONS).toList();
        Map<String, Integer> coverage = coverage(owner, today);
        if (opinions.isEmpty() || coverage.isEmpty()) {
            return Optional.empty();
        }
        String ask = lived(AiFeature.EXPERT_PREDICTION, owner, today)
                + predictionPayload(owner, today, opinions, coverage);
        String answer = llmCallContextHolder.runWith(PREDICTION_CONTEXT, () -> companionLlm.completeSmart(
                promptPersona.render(owner, PREDICTION_PROMPT), ask));
        ParsedPrediction parsed = parsePrediction(answer);
        Optional<PredictionEntity> row = parsed == null ? Optional.empty() : validatePrediction(owner, today, parsed, coverage);
        if (row.isEmpty()) {
            log.warn("Szakértők prediction for {} discarded", owner);
            return Optional.empty();
        }
        return Optional.of(predictions.saveAndFlush(row.get()));
    }

    /** How his days look now, from the common source. */
    private String lived(AiFeature feature, UUID owner, LocalDate today) {
        return snapshots.render(feature, owner, today).strip() + BACKGROUND;
    }

    private String predictionPayload(UUID owner, LocalDate today, List<CharacterClaimEntity> opinions,
                                     Map<String, Integer> coverage) {
        StringBuilder sb = new StringBuilder("VÉLEMÉNYEK ([claimId] szakértő: szöveg):\n");
        for (CharacterClaimEntity c : opinions) {
            sb.append('[').append(c.getId()).append("] ").append(c.getProposedBy()).append(": ")
                    .append(c.getText().strip().replaceAll("\\s+", " ")).append('\n');
        }
        sb.append("\nMÉRHETŐ ÉRTÉKEK (kulcs, név, ennyi napról van adat az utolsó 14-ből, az átlaguk):\n");
        coverage.forEach((metric, days) -> {
            var values = unpausedValues(owner, metric, today).values();
            BigDecimal mean = values.stream().reduce(BigDecimal.ZERO, BigDecimal::add)
                    .divide(BigDecimal.valueOf(Math.max(1, values.size())), 1, java.math.RoundingMode.HALF_UP);
            sb.append(metric).append(" (").append(DailyMetricReader.label(metric)).append("): ").append(days)
                    .append(" nap, átlag ").append(mean.toPlainString()).append('\n');
        });
        sb.append("\nÖSSZEHASONLÍTÓK: lt | gt");
        return sb.toString();
    }

    private Optional<PredictionEntity> validatePrediction(UUID owner, LocalDate today, ParsedPrediction p,
                                                          Map<String, Integer> coverage) {
        UUID claimId;
        try {
            claimId = UUID.fromString(p.claimId());
        } catch (RuntimeException e) {
            return Optional.empty();
        }
        Optional<CharacterClaimEntity> claim = claims.findByIdAndCreatedBy(claimId, owner)
                .filter(c -> "ACTIVE".equals(c.getStatus()) && !Boolean.TRUE.equals(c.getSensitive())
                        && SzakertokCatalog.shown(c.getProposedBy()));
        if (claim.isEmpty() || !claim.get().getProposedBy().equals(p.expertKey())
                || blank(p.sentence()) || p.sentence().strip().length() > MAX_SENTENCE
                || !coverage.containsKey(p.metricKey()) || !validOp(p.targetOp())
                || !plausible(p.metricKey(), p.targetValue())
                || p.dayOffset() == null || p.dayOffset() < 1 || p.dayOffset() > MAX_DAY_OFFSET) {
            return Optional.empty();
        }
        ParsedCondition cond = p.condition();
        if (cond != null && (!DailyMetricReader.supported(cond.metricKey()) || !validOp(cond.op())
                || !plausible(cond.metricKey(), cond.value()))) {
            return Optional.empty();
        }
        LocalDate day = today.plusDays(p.dayOffset());
        PredictionEntity e = new PredictionEntity();
        e.setCreatedBy(owner);
        e.setExpertKey(p.expertKey());
        e.setSourceClaimId(claimId);
        e.setWeekStart(today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)));
        e.setBasis(p.sentence().strip());
        e.setTitle(e.getBasis().length() > 200 ? e.getBasis().substring(0, 200) : e.getBasis());
        e.setConfidence(null);
        e.setMetricKey(p.metricKey());
        e.setTargetOp(p.targetOp());
        e.setTargetValue(p.targetValue());
        e.setExpectedDirection(PredictionEntity.OP_LT.equals(p.targetOp())
                ? PredictionEntity.DIRECTION_DOWN : PredictionEntity.DIRECTION_UP);
        e.setValidFrom(day);
        e.setValidTo(day);
        if (cond != null) {
            e.setConditionMetric(cond.metricKey());
            e.setConditionOp(cond.op());
            e.setConditionValue(cond.value());
            e.setConditionDay(today);
        }
        e.setStatus(PredictionEntity.STATUS_PENDING);
        e.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return Optional.of(e);
    }

    private static boolean validOp(String op) {
        return PredictionEntity.OP_LT.equals(op) || PredictionEntity.OP_GT.equals(op);
    }

    /** A threshold inside what the value can really be: sleep 3–12 hours, the 1–10 scales 1–10. */
    private static boolean plausible(String metric, BigDecimal value) {
        if (value == null || metric == null) {
            return false;
        }
        boolean hours = DailyMetricReader.SLEEP_AVG.equals(metric);
        return DailyMetricReader.supported(metric)
                && value.compareTo(BigDecimal.valueOf(hours ? 3 : 1)) >= 0
                && value.compareTo(BigDecimal.valueOf(hours ? 12 : 10)) <= 0;
    }

    private ParsedPrediction parsePrediction(String answer) {
        if (answer == null) {
            return null;
        }
        int start = answer.indexOf('{');
        int end = answer.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return null;
        }
        try {
            return ModelJson.readValue(objectMapper, answer.substring(start, end + 1), ParsedPrediction.class);
        } catch (Exception e) {
            log.warn("Szakértők prediction answer failed to parse: {}", AnswerLog.failure(e));
            return null;
        }
    }

    private boolean guardHolds(UUID owner, LocalDate today) {
        if (council.offer(owner).isPresent() || council.active(owner).isPresent()
                || council.undecidedResult(owner).isPresent()) {
            return true;
        }
        if (!seasonExperiments.findByCreatedByAndStatus(owner, SeasonExperimentEntity.STATUS_RUNNING).isEmpty()) {
            return true;
        }
        Instant quietSince = today.minusDays(OFFER_QUIET_DAYS).atStartOfDay(SzakertokFeedService.ZONE).toInstant();
        return experiments.findByCreatedByAndSourceAndStatusInAndDeletedFalseOrderByGeneratedAtDesc(
                        owner, ExperimentEntity.SOURCE_COUNCIL, List.of(ExperimentEntity.STATUS_DISMISSED)).stream()
                .anyMatch(e -> e.getDecidedAt() != null && e.getDecidedAt().isAfter(quietSince));
    }

    /** The last 14 days' values of a metric without the days a „Most ne tanulj” pause touched. */
    private Map<LocalDate, BigDecimal> unpausedValues(UUID owner, String metric, LocalDate today) {
        Map<LocalDate, BigDecimal> values = new java.util.HashMap<>(
                metrics.values(owner, metric, today.minusDays(14), today.minusDays(1)));
        values.keySet().removeAll(learningPause.pausedDays(owner, today.minusDays(14), today.minusDays(1)));
        return values;
    }

    /** One measured value and on how many of the last 14 (unpaused) days it has data. */
    public record MetricCoverage(String key, int covered) {}

    /** The coverage of every measured value, the needed count, and whether none reaches it (nothing can start). */
    public record DataStatus(int needed, List<MetricCoverage> metrics) {
        public boolean waiting() {
            return metrics.stream().noneMatch(m -> m.covered() >= needed);
        }

        public int best() {
            return metrics.stream().mapToInt(MetricCoverage::covered).max().orElse(0);
        }
    }

    /** Covered days per measured value — the single counting rule behind both the proposals and the „adatra vár” signal. */
    public DataStatus dataStatus(UUID owner, LocalDate today) {
        List<MetricCoverage> out = new java.util.ArrayList<>();
        for (String metric : DailyMetricReader.METRICS) {
            out.add(new MetricCoverage(metric, unpausedValues(owner, metric, today).size()));
        }
        return new DataStatus(properties.minCoveredDays(), out);
    }

    /** Measured values with enough data in the last 14 days, with how many days. */
    private Map<String, Integer> coverage(UUID owner, LocalDate today) {
        Map<String, Integer> out = new LinkedHashMap<>();
        for (MetricCoverage m : dataStatus(owner, today).metrics()) {
            if (m.covered() >= properties.minCoveredDays()) {
                out.put(m.key(), m.covered());
            }
        }
        return out;
    }

    private String payload(List<CharacterClaimEntity> opinions, Map<String, Integer> coverage) {
        StringBuilder sb = new StringBuilder("VÉLEMÉNYEK ([claimId] szakértő: szöveg):\n");
        for (CharacterClaimEntity c : opinions) {
            sb.append('[').append(c.getId()).append("] ").append(c.getProposedBy()).append(": ")
                    .append(c.getText().strip().replaceAll("\\s+", " ")).append('\n');
        }
        sb.append("\nMÉRHETŐ ÉRTÉKEK (kulcs, név, ennyi napról van adat az utolsó 14-ből):\n");
        coverage.forEach((metric, days) -> sb.append(metric).append(" (").append(DailyMetricReader.label(metric))
                .append("): ").append(days).append(" nap\n"));
        sb.append("\nIRÁNYOK: up | down");
        return sb.toString();
    }

    private Optional<ExperimentEntity> validate(UUID owner, Parsed p, Map<String, Integer> coverage) {
        UUID claimId;
        try {
            claimId = UUID.fromString(p.claimId());
        } catch (RuntimeException e) {
            return Optional.empty();
        }
        Optional<CharacterClaimEntity> claim = claims.findByIdAndCreatedBy(claimId, owner)
                .filter(c -> "ACTIVE".equals(c.getStatus()) && !Boolean.TRUE.equals(c.getSensitive())
                        && SzakertokCatalog.shown(c.getProposedBy()));
        if (claim.isEmpty() || !claim.get().getProposedBy().equals(p.expertKey())
                || blank(p.title()) || p.title().strip().length() > MAX_TITLE
                || blank(p.hypothesis()) || blank(p.askText()) || p.askText().strip().length() > MAX_ASK
                || !ASKS_YESTERDAY.matcher(p.askText().strip()).find()
                || !coverage.containsKey(p.metricKey())
                || !("up".equals(p.expectedDirection()) || "down".equals(p.expectedDirection()))) {
            return Optional.empty();
        }
        ExperimentEntity e = new ExperimentEntity();
        e.setCreatedBy(owner);
        e.setSource(ExperimentEntity.SOURCE_COUNCIL);
        e.setStatus(ExperimentEntity.STATUS_PROPOSED);
        e.setExpertKey(p.expertKey());
        e.setSourceClaimId(claimId);
        e.setTitle(p.title().strip());
        e.setHypothesis(p.hypothesis().strip());
        e.setAskText(p.askText().strip());
        e.setMetricKey(p.metricKey());
        e.setExpectedDirection(p.expectedDirection());
        e.setTotalDays(TOTAL_DAYS);
        e.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return Optional.of(e);
    }

    private Parsed parse(String answer) {
        if (answer == null) {
            return null;
        }
        int start = answer.indexOf('{');
        int end = answer.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return null;
        }
        try {
            return ModelJson.readValue(objectMapper, answer.substring(start, end + 1), Parsed.class);
        } catch (Exception e) {
            log.warn("Szakértők experiment answer failed to parse: {}", AnswerLog.failure(e));
            return null;
        }
    }

    private static boolean blank(String s) {
        return s == null || s.isBlank();
    }
}
