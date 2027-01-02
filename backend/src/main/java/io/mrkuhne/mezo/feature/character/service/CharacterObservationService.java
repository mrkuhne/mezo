package io.mrkuhne.mezo.feature.character.service;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.character.detector.DetectorRegistry;
import io.mrkuhne.mezo.feature.character.detector.DetectorSignal;
import io.mrkuhne.mezo.feature.character.entity.CharacterObservationEntity;
import io.mrkuhne.mezo.feature.character.entity.ObservationDimensionKeysEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ObservationSignalsEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterReplyRepository;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.util.DigestUtils;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * Nightly expert observation pass (Karakter spec §5/§6, mezo-1gim.3): runs the detector
 * registry over one day, groups the fired signals by expert, and asks each affected expert
 * (one cheap-tier {@link CompanionLlm} call each, in its own persona) for 0..3 grounded
 * observations. Per-expert isolation — a broken/unparseable answer for one expert never blocks
 * the others, and the quiet day (no signals at all) never calls the LLM.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.CHARACTER_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
        havingValue = "true")
public class CharacterObservationService {

    /** The observation prompt's first line — the fake LLM keys its deterministic answer on it. */
    public static final String OBSERVATION_MARKER = "KARAKTER-MEGFIGYELÉS-FELADAT";

    private static final String BACKGROUND = """


            A fenti kép csak háttér: abban segít, hogy jól értsd az alábbi jeleket. Megfigyelést kizárólag a számozott
            jelekről írj, a képből ne keress újat, de ne is mondj neki ellent: ha a nap megmagyarázza a jelet (betegség,
            utazás, más mozgás), azt vedd figyelembe.

            """;

    private static final int MAX_DRAFTS_PER_EXPERT = 3;
    private static final short MIN_SALIENCE = 1;
    private static final short MAX_SALIENCE = 5;
    private static final short DEFAULT_SALIENCE = 3;

    private static final Set<String> KNOWN_DIMENSION_KEYS = CharacterCoreCatalog.SEEDED.stream()
            .map(CharacterCoreCatalog.CoreDimension::key)
            .collect(Collectors.toUnmodifiableSet());

    private final CharacterCouncilBudget budget;
    private final DetectorRegistry detectorRegistry;
    private final CharacterSignalReads signalReads;
    private final CharacterObservationRepository observationRepository;
    private final CharacterReplyRepository replyRepository;
    private final CompanionLlm companionLlm;
    private final ObjectMapper objectMapper;
    private final LlmCallContextHolder llmCallContextHolder;
    private final CharacterRunLog runLog;
    private final PromptPersona promptPersona;
    private final LearningPauseService learningPause;
    private final ContextSnapshotAssembler snapshots;
    private final SensitivityGate gate;
    private final PlatformTransactionManager transactionManager;

    /** One drafted observation as the LLM returns it, before validation/clamping. */
    record Draft(String text, Integer salience, List<String> dimensionKeys) {}

    private record ExpertResult(List<CharacterObservationEntity> rows, boolean success) {}

    /** What the day asks now, and what the run will have seen when the experts have answered. */
    private record Look(boolean first, Map<String, DetectorSignal> now, Set<String> seen,
                        Map<String, List<DetectorSignal>> questions) {}

    private record Answers(List<CharacterObservationEntity> rows, boolean success, Set<String> answered) {}

    /**
     * Runs the nightly pass for one owner/day; returns the number of observation rows written. The experts are asked
     * between two short transactions: no connection waits for the model.
     */
    public int generateForDay(UUID owner, LocalDate day) {
        if (learningPause.isPausedDay(owner, day)) {
            // mezo-rrjxe ("Most ne tanulj"): a paused day/period yields no persisted observation
            return 0;
        }
        TransactionTemplate transaction = new TransactionTemplate(transactionManager);
        Look look = transaction.execute(tx -> look(owner, day).orElse(null));
        if (look == null) return 0;
        Answers answers = budget.run(owner, false, () -> ask(owner, day, look.questions()));
        return Objects.requireNonNull(transaction.execute(tx -> keep(owner, day, look, answers)));
    }

    /**
     * The first look asks every expert with a signal. A finished day is looked at again on the nights that follow
     * (mezo-r36n9.585): a late log or a correction changes its signals, and only what changed is asked. An observation
     * whose signal is gone is taken back unless the council has discussed it or he has answered it.
     */
    private Optional<Look> look(UUID owner, LocalDate day) {
        CharacterRunLog.Observed before = runLog.observed(owner, day);
        Map<String, DetectorSignal> now = new LinkedHashMap<>();
        try {
            detectorRegistry.runAll(signalReads.gather(owner, day))
                    .forEach(signal -> now.put(mark(signal.detectorKey(), signal.summary()), signal));
        } catch (RuntimeException failure) {
            if (!before.succeeded()) runLog.recordObservationFailure(owner, day);
            log.warn("Observation input gathering failed for owner {} day {}", owner, day, failure);
            return Optional.empty();
        }
        if (!before.succeeded()) return Optional.of(firstLook(owner, day, now, before.seen()));
        if (before.seen() == null) {
            runLog.recordSeen(owner, day, now.keySet());
            return Optional.empty();
        }
        return secondLook(owner, day, now, before.seen());
    }

    private Look firstLook(UUID owner, LocalDate day, Map<String, DetectorSignal> now, Set<String> seenBefore) {
        Set<String> seen = new LinkedHashSet<>(seenBefore == null ? Set.of() : seenBefore);
        Set<String> spoke = new HashSet<>(); // idempotent catch-up re-run
        observationRepository.findByCreatedByAndDay(owner, day).forEach(row -> {
            spoke.add(row.getExpertKey());
            seen.addAll(marks(row));
        });
        Map<String, List<DetectorSignal>> questions = byExpert(open(now, seen));
        questions.keySet().removeAll(spoke);
        return new Look(true, now, seen, questions);
    }

    private Optional<Look> secondLook(UUID owner, LocalDate day, Map<String, DetectorSignal> now,
                                      Set<String> seenBefore) {
        List<CharacterObservationEntity> untrue = untrue(owner, day, now);
        Set<String> seen = new LinkedHashSet<>(seenBefore);
        untrue.forEach(row -> seen.removeAll(marks(row)));
        List<DetectorSignal> open = open(now, seen);
        return open.isEmpty() && untrue.isEmpty() ? Optional.empty()
                : Optional.of(new Look(false, now, seen, byExpert(open)));
    }

    private int keep(UUID owner, LocalDate day, Look look, Answers answers) {
        Set<String> seen = new LinkedHashSet<>(look.seen());
        seen.addAll(answers.answered()); // what got no answer stays open for the next night
        List<String> experts = List.copyOf(look.questions().keySet());
        int written = answers.rows().size();
        if (look.first()) {
            observationRepository.saveAll(answers.rows());
            // Valid [] and zero detector signals are quiet SUCCESS; parse/provider failures are
            // FAILED even when another expert produced useful rows. Readiness shares this commit.
            runLog.recordObservation(owner, day, written, experts.size(), detectorKeys(look.now().values()), experts,
                    answers.success(), seen);
            return written;
        }
        // read again: he may have answered one while the experts were thinking
        List<CharacterObservationEntity> untrue = untrue(owner, day, look.now());
        observationRepository.deleteAll(untrue);
        observationRepository.saveAll(answers.rows());
        runLog.recordSecondLook(owner, day, written - untrue.size(), experts.size(),
                detectorKeys(look.questions().values().stream().flatMap(List::stream).toList()), experts, seen);
        return written;
    }

    private Answers ask(UUID owner, LocalDate day, Map<String, List<DetectorSignal>> questions) {
        List<CharacterObservationEntity> rows = new ArrayList<>();
        boolean success = true;
        Set<String> answered = new LinkedHashSet<>();
        String lived = questions.isEmpty() ? "" : lived(owner, day);
        for (Map.Entry<String, List<DetectorSignal>> question : questions.entrySet()) {
            ExpertResult result = generateForExpert(owner, day, question.getKey(), question.getValue(), lived);
            rows.addAll(result.rows());
            success &= result.success();
            if (result.success()) {
                question.getValue().forEach(signal -> answered.add(mark(signal.detectorKey(), signal.summary())));
            }
        }
        return new Answers(rows, success, answered);
    }

    /** The day behind the signals, from the common source: nothing here picks what is told. */
    private String lived(UUID owner, LocalDate day) {
        return snapshots.facts(AiFeature.OBSERVATION, owner, day, gate.proactive()).text().strip() + BACKGROUND;
    }

    /** What an expert said of a signal that is gone. */
    private List<CharacterObservationEntity> untrue(UUID owner, LocalDate day, Map<String, DetectorSignal> now) {
        return observationRepository.findByCreatedByAndDay(owner, day).stream()
                .filter(row -> marks(row).stream().anyMatch(mark -> !now.containsKey(mark)))
                .filter(row -> mayBeTakenBack(owner, row)).toList();
    }

    private static List<DetectorSignal> open(Map<String, DetectorSignal> now, Set<String> seen) {
        return now.entrySet().stream().filter(entry -> !seen.contains(entry.getKey()))
                .map(Map.Entry::getValue).toList();
    }

    private static Map<String, List<DetectorSignal>> byExpert(Collection<DetectorSignal> signals) {
        return signals.stream().collect(
                Collectors.groupingBy(DetectorSignal::expertKey, LinkedHashMap::new, Collectors.toList()));
    }

    private static List<String> detectorKeys(Collection<DetectorSignal> signals) {
        return signals.stream().map(DetectorSignal::detectorKey).distinct().toList();
    }

    /** His own words and an experiment's outcome name their source; the rows of this pass name none. */
    private boolean mayBeTakenBack(UUID owner, CharacterObservationEntity row) {
        return row.getConsumedByConferenceId() == null
                && row.getSignals().signals().stream().allMatch(signal -> signal.refIds().isEmpty())
                && !replyRepository.existsByCreatedByAndSourceTypeAndSourceId(owner, "OBSERVATION", row.getId());
    }

    private static List<String> marks(CharacterObservationEntity row) {
        return row.getSignals().signals().stream().map(signal -> mark(signal.detectorKey(), signal.summary())).toList();
    }

    /** A hash, because a signal can quote him and the run is no place for his words. */
    private static String mark(String detectorKey, String summary) {
        return DigestUtils.md5DigestAsHex((detectorKey + '\n' + summary).getBytes(StandardCharsets.UTF_8));
    }

    private ExpertResult generateForExpert(UUID owner, LocalDate day, String expertKey, List<DetectorSignal> expertSignals,
                                           String lived) {
        CharacterExpertCatalog.Expert expert;
        String raw;
        try {
            // byKey lives inside the try too: an unknown expertKey must skip only THIS expert,
            // never abort the whole per-day pass — same per-expert isolation contract as the LLM
            // call below.
            expert = CharacterExpertCatalog.byKey(expertKey);
            String systemPrompt =
                    promptPersona.render(owner, OBSERVATION_MARKER + "\n" + expert.systemPersona() + "\n" + outputContract());
            String userMessage = lived + userMessage(day, expertSignals);
            raw = llmCallContextHolder.runWith(
                    LlmCallContext.of(AiFeature.OBSERVATION, "observe", "expert", null),
                    () -> companionLlm.complete(systemPrompt, userMessage));
        } catch (Exception e) {
            log.warn("Observation generation failed for owner {} expert {} day {}", owner, expertKey, day, e);
            return new ExpertResult(List.of(), false);
        }

        Optional<List<Draft>> parsed = parse(raw, owner, expertKey, day);
        if (parsed.isEmpty()) return new ExpertResult(List.of(), false);
        List<Draft> drafts = parsed.get();
        if (drafts.isEmpty()) return new ExpertResult(List.of(), true);

        ObservationSignalsEnvelope signalsEnvelope = new ObservationSignalsEnvelope(expertSignals.stream()
                .map(s -> new ObservationSignalsEnvelope.Signal(s.detectorKey(), s.summary(), List.of()))
                .toList());

        List<CharacterObservationEntity> rows = new ArrayList<>();
        for (Draft draft : drafts) {
            if (rows.size() >= MAX_DRAFTS_PER_EXPERT) {
                break;
            }
            if (draft == null || draft.text() == null || draft.text().isBlank()) {
                continue;
            }
            CharacterObservationEntity entity = new CharacterObservationEntity();
            entity.setCreatedBy(owner);
            entity.setExpertKey(expertKey);
            entity.setDay(day);
            entity.setText(draft.text());
            entity.setSalience(clampSalience(draft.salience()));
            entity.setDimensionKeys(new ObservationDimensionKeysEnvelope(resolveDimensionKeys(draft, expert)));
            entity.setSignals(signalsEnvelope);
            entity.setConsumedByConferenceId(null);
            rows.add(entity);
        }
        return new ExpertResult(rows, !rows.isEmpty());
    }

    private static String outputContract() {
        return """
                Válaszolj KIZÁRÓLAG egy JSON tömbbel, magyarázat és formázás nélkül, pontosan ebben \
                a formában: [{"text":"...","salience":1-5,"dimensionKeys":["..."]}]. 0–3 megfigyelést \
                adj, mindegyiket a saját hangodon fogalmazd meg, KIZÁRÓLAG a felsorolt jelek alapján — \
                ne találj ki számot vagy tényt, amit a jelek nem tartalmaznak.""";
    }

    private static String userMessage(LocalDate day, List<DetectorSignal> signals) {
        StringBuilder sb = new StringBuilder("Nap: ").append(day);
        int i = 1;
        for (DetectorSignal signal : signals) {
            sb.append('\n').append(i++).append(". ").append(signal.detectorKey())
                    .append(": ").append(signal.summary());
        }
        return sb.toString();
    }

    private Optional<List<Draft>> parse(String raw, UUID owner, String expertKey, LocalDate day) {
        if (raw == null || raw.isBlank()) {
            log.warn("Observation answer was blank for owner {} expert {} day {}", owner, expertKey, day);
            return Optional.empty();
        }
        String cleaned = stripFences(raw);
        try {
            return Optional.ofNullable(objectMapper.readValue(cleaned, new TypeReference<List<Draft>>() {}));
        } catch (Exception e) {
            log.warn("Observation answer was not parseable JSON for owner {} expert {} day {} — dropping: {}",
                    owner, expertKey, day, AnswerLog.describe(raw, e));
            return Optional.empty();
        }
    }

    /** Strips optional ```json fences (and surrounding prose) — mirrors FactExtractionService's idiom. */
    private static String stripFences(String raw) {
        String trimmed = raw.strip();
        if (trimmed.startsWith("```")) {
            int firstNewline = trimmed.indexOf('\n');
            trimmed = firstNewline >= 0 ? trimmed.substring(firstNewline + 1) : trimmed;
            int fenceEnd = trimmed.lastIndexOf("```");
            if (fenceEnd >= 0) {
                trimmed = trimmed.substring(0, fenceEnd);
            }
        }
        int start = trimmed.indexOf('[');
        int end = trimmed.lastIndexOf(']');
        return start >= 0 && end > start ? trimmed.substring(start, end + 1) : trimmed.strip();
    }

    private static Short clampSalience(Integer salience) {
        int value = salience == null ? DEFAULT_SALIENCE : salience;
        return (short) Math.max(MIN_SALIENCE, Math.min(MAX_SALIENCE, value));
    }

    private static List<String> resolveDimensionKeys(Draft draft, CharacterExpertCatalog.Expert expert) {
        List<String> filtered = draft.dimensionKeys() == null ? List.of() : draft.dimensionKeys().stream()
                .filter(Objects::nonNull).filter(KNOWN_DIMENSION_KEYS::contains)
                .toList();
        return filtered.isEmpty() ? List.of(expert.primaryDimensionKey()) : filtered;
    }
}
