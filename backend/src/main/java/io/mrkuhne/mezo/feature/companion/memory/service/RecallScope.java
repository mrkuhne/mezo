package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.context.QueryIntent;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryCandidate;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.companion.repository.SensitivityQuery;
import io.mrkuhne.mezo.feature.companion.repository.SensitivityQuery.Label;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

/**
 * Atlas 4.2 (mezo-r36n9.485.13): what one recall may look for and bring back — the period, tense and topics of the
 * question (switch {@code query-intent}) and the sensitive areas that are open (switch {@code sensitivity-gate}). Runs on
 * the caller's thread, before the ranking, so neither the ranking, the audit nor the prompt ever sees a closed memory.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class RecallScope {

    /** The retriever name of a fact's earlier versions; they join the ranking of a question about the past. */
    static final String HISTORY = "history";
    /** Earlier versions one question may bring back. */
    private static final int MAX_VERSIONS = 5;
    private static final int STEM = 5;
    private static final Set<String> SUMMARIES = Set.of("daily_summary", "weekly_summary", "monthly_summary");
    private static final Set<String> OWN_OBSERVATION =
            Set.of(KnowledgeFactEntity.SOURCE_PATTERN, KnowledgeFactEntity.SOURCE_WEEKLY_REVIEW);

    private final AtlasMemoryProperties atlas;
    private final SensitivityGate gate;
    private final SensitivityQuery query;
    private final FactHistoryService history;

    /** Whether the question is the owner's own: only then do its words say anything about period, tense and topic. */
    public boolean readsIntent(MemoryRequest request) {
        return atlas.queryIntent() && (request.consumerPolicy() == ConsumerPolicy.CHAT_AMBIENT
                || request.consumerPolicy() == ConsumerPolicy.PERSONAL_CONTEXT);
    }

    public QueryIntent intent(MemoryRequest request) {
        return readsIntent(request) ? QueryIntent.of(request.currentQuery(), request.asOf()) : QueryIntent.NONE;
    }

    /**
     * The areas open for this recall: the caller's, else by consumer. A question opens its own; a message Atlas starts
     * carries no relationship and no special memory; the memoir is his own diary page, and the offline readers
     * (reflection, extraction, character evidence) write no message — what they conclude is gated where it is shown.
     */
    public OpenAreas areas(MemoryRequest request) {
        if (!gate.on()) {
            return OpenAreas.ALL;
        }
        if (request.areas() != null) {
            return request.areas();
        }
        return switch (request.consumerPolicy()) {
            case CHAT_AMBIENT, PERSONAL_CONTEXT, SIMILAR_DAYS ->
                    gate.forQuestion(request.userId(), request.conversationId(), request.currentQuery());
            case MORNING_BRIEFING, PREDICTION_EVIDENCE -> gate.proactive();
            case WEEKLY_MEMOIR, REFLECTION, CHARACTER_EVIDENCE, EXTRACTION -> OpenAreas.ALL;
        };
    }

    /** The stored labels of the candidates by stable id; read only when something depends on them. */
    public Map<UUID, Label> labels(MemoryRequest request, QueryIntent intent, OpenAreas areas,
            Map<String, List<MemoryCandidate>> candidates) {
        if (areas.all() && intent.topics().isEmpty()) {
            return Map.of();
        }
        Set<UUID> items = ids(candidates, c -> c.memoryItemId());
        Set<UUID> facts = ids(candidates, c -> "knowledge_fact".equals(c.candidateKind()) ? c.sourceId() : null);
        try {
            Map<UUID, Label> labels = new HashMap<>(query.itemLabels(request.userId(), items));
            labels.putAll(query.factLabels(request.userId(), facts));
            return labels;
        } catch (RuntimeException e) {
            log.warn("Atlas memory labels could not be read — the words alone decide", e);
            return Map.of();
        }
    }

    /** The candidates without what a closed area holds; a summary only loses the sentences about it. */
    public Map<String, List<MemoryCandidate>> open(Map<String, List<MemoryCandidate>> candidates, OpenAreas areas,
            Map<UUID, Label> labels) {
        if (areas.all()) {
            return candidates;
        }
        Map<String, List<MemoryCandidate>> kept = new LinkedHashMap<>();
        candidates.forEach((retriever, found) -> kept.put(retriever, found.stream()
                .map(candidate -> open(candidate, areas, label(candidate, labels))).filter(Objects::nonNull).toList()));
        return Collections.unmodifiableMap(kept);
    }

    private static MemoryCandidate open(MemoryCandidate candidate, OpenAreas areas, Label label) {
        // the title is the owner's words too (a journal page's headline)
        String said = candidate.label() == null ? candidate.content() : candidate.label() + "\n" + candidate.content();
        if (label.source() != null && OWN_OBSERVATION.contains(label.source())
                ? areas.allowsObservation(label.sensitivity(), said) : areas.allows(label.sensitivity(), said)) {
            return candidate;
        }
        if (!SUMMARIES.contains(candidate.sourceKind()) || !areas.allows(null, candidate.label())) {
            return null;
        }
        String rest = areas.allowedPart(label.sensitivity(), candidate.content());
        return rest == null ? null : candidate.withContent(rest);
    }

    static boolean sharesTopic(MemoryCandidate candidate, Map<UUID, Label> labels, Set<String> topics) {
        return !topics.isEmpty() && label(candidate, labels).topics().stream().anyMatch(topics::contains);
    }

    private static Label label(MemoryCandidate candidate, Map<UUID, Label> labels) {
        UUID id = candidate.memoryItemId() != null ? candidate.memoryItemId() : candidate.sourceId();
        return id == null ? Label.NONE : labels.getOrDefault(id, Label.NONE);
    }

    /**
     * The earlier versions a question about the past asks for: those sharing a content word with it, or that stood in the
     * period it names. Each says from when until when it was true. Empty without {@code change-history}.
     */
    public List<MemoryCandidate> earlierVersions(MemoryRequest request, QueryIntent intent) {
        if (!intent.historical() || !history.on()) {
            return List.of();
        }
        try {
            Set<String> asked = stems(request.currentQuery());
            Map<UUID, Scored> best = new LinkedHashMap<>();
            for (FactHistoryService.FactPast past : history.pasts(request.userId())) {
                KnowledgeFactEntity fact = past.fact();
                if (!fact.isIncludeInPrompt() && !past.history().ended()) {
                    continue; // muted by the owner: its past stays quiet as well
                }
                List<FactHistoryService.Version> versions = new ArrayList<>(past.history().earlier());
                if (past.history().ended()) {
                    versions.add(new FactHistoryService.Version(fact.getId(), fact.getFactText(), fact.getValidFrom(),
                            fact.getValidTo(), past.history().endedHow()));
                }
                Set<String> about = stems(fact.getFactText());
                for (FactHistoryService.Version version : versions) {
                    long shared = stems(version.text()).stream().filter(asked::contains).count()
                            + about.stream().filter(asked::contains).count();
                    boolean stoodThen = intent.window().filter(w -> w.explicit()).map(w -> version.until() != null
                            && !version.until().isBefore(w.from())
                            && (version.from() == null || !version.from().isAfter(w.to()))).orElse(false);
                    if (shared > 0 || stoodThen && sharesTopic(fact, intent.topics())) {
                        best.merge(version.factId(), new Scored(version, shared), (a, b) -> a.score() >= b.score() ? a : b);
                    }
                }
            }
            return best.values().stream().sorted(Comparator.comparingLong(Scored::score).reversed()
                            .thenComparing(s -> s.version().until(), Comparator.nullsLast(Comparator.reverseOrder())))
                    .limit(MAX_VERSIONS).map(Scored::version).map(RecallScope::candidate).toList();
        } catch (RuntimeException e) {
            log.warn("Atlas earlier versions could not be read — the recall goes on without them", e);
            return List.of();
        }
    }

    private static boolean sharesTopic(KnowledgeFactEntity fact, Set<String> topics) {
        return fact.getTopic() != null && topics.contains(fact.getTopic());
    }

    private static MemoryCandidate candidate(FactHistoryService.Version version) {
        return new MemoryCandidate(HISTORY, "knowledge_fact", version.factId(), null, version.factId(), "knowledge_fact",
                "korábban igaz tény", version.text() + stood(version.from(), version.until()), version.until(), 1.0, false,
                false, 0.5, null, null);
    }

    private static String stood(LocalDate from, LocalDate until) {
        if (until == null) {
            return " (már nem érvényes)";
        }
        return from == null ? " (eddig volt érvényes: " + until + ")" : " (ekkor volt érvényes: " + from + " – " + until + ")";
    }

    private static Set<String> stems(String text) {
        return text == null ? Set.of() : Arrays.stream(ToolText.fold(text).split("[^\\p{L}\\p{N}]+"))
                .filter(word -> word.length() >= STEM).map(word -> word.substring(0, STEM)).collect(Collectors.toSet());
    }

    private static Set<UUID> ids(Map<String, List<MemoryCandidate>> candidates,
            java.util.function.Function<MemoryCandidate, UUID> id) {
        return candidates.values().stream().flatMap(Collection::stream).map(id).filter(Objects::nonNull)
                .collect(Collectors.toSet());
    }

    private record Scored(FactHistoryService.Version version, long score) {
    }
}
