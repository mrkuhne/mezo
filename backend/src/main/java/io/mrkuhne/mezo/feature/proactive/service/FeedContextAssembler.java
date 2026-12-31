package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextBlock;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.PersonalContextAssembler;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.journal.repository.JournalEntryRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.text.SafeTruncate;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.CONTEXTUAL_FEED_SWITCH,
        FeaturesConfiguration.PROACTIVE_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class FeedContextAssembler {
    private final FeedContinuityService continuity;
    private final PersonalContextAssembler personal;
    private final ContextSnapshotAssembler snapshot;
    private final ObjectProvider<MemoryContextBlock> memory;
    private final io.mrkuhne.mezo.feature.proactive.config.ContextualFeedProperties properties;
    /** COMPANION_SWITCH already gates this class, but the bean graph still resolves it lazily via
     *  a provider — the house pattern for garnish blocks (see {@code PeopleSnapshotBlock}). */
    private final ObjectProvider<KnowledgeFactService> knowledgeFacts;
    private final MemoryFence fence;
    private final JournalEntryRepository journal;
    private final SensitivityGate gate;
    private final AlreadySaid alreadySaid;

    private static final int JOURNAL_ENTRIES = 3;

    /** Folded word stems of the advice grounding that open a snapshot line. */
    private static final Map<String, List<String>> ADVICE_AREAS = Map.of(
            "[Regeneráció]", List.of("alv", "alud", "lefek", "ebred", "faradt", "pihen", "stressz", "energia", "check"),
            "[Mai üzemanyag]", List.of("feher", "kcal", "kaloria", "etkez", "etel", "viz", "hidrat", "reggeli",
                    "ebed", "vacsora", "szenhidrat"),
            "[Edzés]", List.of("edzes", "gym", "sport", "futas", "terheles", "mozgas", "szett", "pihenonap"),
            "[Cél]", List.of("cel", "suly", "fogy", "tomeg"),
            "[Gyógyszer]", List.of("gyogyszer", "dozis"),
            "[Napi gyakorlat]", List.of("szokas", "napzaras", "reflexio", "fokusz"),
            "[Kapacitás]", List.of("kapacitas", "terheles", "faradt", "stressz", "megbeszel"));

    public FeedContext assemble(UUID userId, LocalDate date, Instant asOf, String kind, String eventEvidence) {
        if ("advice".equals(kind)) {
            return advice(userId, date, asOf, eventEvidence == null ? "" : eventEvidence);
        }
        var prior = continuity.render(userId, date, asOf, kind);
        String whole = snapshot.render(userId, date);
        String current = CompanionMessageEntity.DAILY_KINDS.contains(kind) ? WithoutGaps.of(whole) : whole;
        String evidence = eventEvidence == null ? "" : eventEvidence;
        String query = kind + " " + SafeTruncate.truncate(evidence.isBlank() ? current : evidence,
                properties.messageMaxChars());
        var block = memory.getIfAvailable();
        var recalled = block == null ? MemoryContextBlock.Rendered.EMPTY
                : block.render(userId, ConsumerPolicy.MORNING_BRIEFING, query, date, false,
                        LlmCallContext.of(AiFeature.MESSAGE, kind), null);
        var refs = new ArrayList<>(prior.refs());
        refs.addAll(recalled.refs());
        return new FeedContext(evidence + "\n" + prior.text() + "\n" + fence.wrap("Személyes háttér", personal.render(userId, date))
                + "\n" + fence.wrap("Megerősített tények", knowledgeFactsBlock(userId)) + "\n" + current + "\n"
                + todaysJournal(userId, date) + recalled.block() + "\n"
                + fenced("Már olvasta", alreadySaid.block(userId, date, kind)),
                prior.priorMessageIds(),
                recalled.retrievalRunId() == null ? List.of() : List.of(recalled.retrievalRunId()), refs);
    }

    /**
     * The advice card personalises ONE picked suggestion. With the whole profile, every knowledge fact and the recall in
     * front of it the model linked unrelated things into health claims (mezo-r36n9.573): it now gets the facts and
     * suggestions, the health limits, the snapshot lines of their own area, his preferences and the earlier advice.
     */
    private FeedContext advice(UUID userId, LocalDate date, Instant asOf, String evidence) {
        var prior = continuity.render(userId, date, asOf, "advice", true);
        String folded = ToolText.fold(evidence);
        var heads = new ArrayList<String>();
        heads.add("AKTUÁLIS ÁLLAPOT");
        ADVICE_AREAS.forEach((head, words) -> {
            if (words.stream().anyMatch(folded::contains)) {
                heads.add(head);
            }
        });
        String current = snapshot.render(userId, date).lines()
                .filter(line -> heads.stream().anyMatch(line::startsWith))
                .collect(Collectors.joining("\n"));
        if (!heads.contains("[Edzés]")) { // the training line carries it; an advice about food or sleep needs it too
            String recovery = snapshot.renderRecovery(userId, date);
            current += recovery.isEmpty() ? "" : "\n" + recovery;
        }
        return new FeedContext(evidence + "\n" + prior.text() + "\n"
                + fence.wrap("Személyes háttér", personal.render(userId, date)) + "\n"
                + fenced("Egészségi korlátok", healthLimitsBlock(userId)) + current,
                prior.priorMessageIds(), List.of(), new ArrayList<>(prior.refs()));
    }

    private String healthLimitsBlock(UUID userId) {
        try {
            return Optional.ofNullable(knowledgeFacts.getIfAvailable())
                    .map(s -> s.renderHealthLimitsBlock(userId))
                    .orElse("");
        } catch (RuntimeException e) {
            log.warn("Health-limit block failed for user {} — continuing without it", userId, e);
            return "";
        }
    }

    /** H2 (mezo-r36n9.573): what he wrote today, behind the gate of every message Atlas starts. */
    private String todaysJournal(UUID userId, LocalDate date) {
        String entries = journal
                .findByCreatedByAndOccurredOnBetweenAndDeletedFalseOrderByOccurredOnDescCreatedAtDesc(userId, date, date)
                .stream()
                .limit(JOURNAL_ENTRIES)
                .map(e -> gate.startedByAtlas(userId, "journal_entry", e.getId(), e.getText()).strip())
                .filter(text -> !text.isEmpty())
                .map(text -> "- " + SafeTruncate.truncate(text.replaceAll("\\s+", " "), properties.messageMaxChars()))
                .collect(Collectors.joining("\n"));
        return entries.isEmpty() ? ""
                : fenced("Mai napló", "[Mai naplóbejegyzések — ma írta, a saját szavai]\n" + entries + "\n");
    }

    /** {@link MemoryFence#wrap} for a block that ends its own line: what follows still starts on a new one. */
    private String fenced(String source, String block) {
        String wrapped = fence.wrap(source, block);
        return wrapped.isEmpty() || wrapped.endsWith("\n") ? wrapped : wrapped + "\n";
    }

    /**
     * S5 (mezo-d6ivw.5): confirmed knowledge facts on the proactive/contextual path — appended
     * right after the personal context, before the snapshot. {@code KnowledgeFactService} is
     * COMPANION_SWITCH-gated like this class, but the fail-open {@link ObjectProvider} + try/catch
     * is the house pattern for garnish blocks: a missing bean or any runtime failure here must
     * never break the surrounding assembly.
     */
    private String knowledgeFactsBlock(UUID userId) {
        try {
            return Optional.ofNullable(knowledgeFacts.getIfAvailable())
                    .map(s -> s.renderPromptBlock(userId))
                    .orElse("");
        } catch (RuntimeException e) {
            log.warn("Knowledge-fact block failed for user {} — continuing without it", userId, e);
            return "";
        }
    }
}
