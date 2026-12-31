package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextBlock;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.service.AiOutputStates;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.medication.service.MedicationCycleService;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklySuggestionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.WeeklySuggestionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * W1 weekly plan-suggestion generator (spec §5): PURE-CODE gather (prior-week daily summaries
 * strictly BEFORE week_start + week totals + facts block + pattern list — the HypothesisPipelineService
 * idiom — plus the standing state: profile, goal, season, mesocycle, kímélő mód, medication) → ONE SMART-tier call → plain
 * Hungarian prose. Empty prior week or blank answer ⇒ NO row (honest absence). Existing row ⇒
 * returned untouched (idempotent; no weekly staleness machinery by decision).
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class WeeklySuggestionGenerator {

    /** Prompt prefix the fake LLM dispatches on — MIRRORED as a literal in FakeCompanionLlm. */
    public static final String WEEKLY_SUGGESTION_MARKER = "HETI-TERVJAVASLAT";

    private static final String PROMPT = WEEKLY_SUGGESTION_MARKER + "\n"
            + "Írj rövid (3-5 mondatos), magyar heti tervjavaslatot {{NÉV}} számára a most kezdődő "
            + "hétre, kizárólag a megadott adatokból. Építs az előző hét összefoglalóira, a "
            + "megerősített tényekre és a mintákra; adj 2-3 konkrét, végrehajtható javaslatot. "
            + "Számot vagy adatot kitalálni tilos; gyógyszer adagolására "
            + "vonatkozó változtatást SOHA ne javasolj — az orvosi döntés. Sima folyószöveggel "
            + "válaszolj, markdown és felsorolás nélkül.";

    private final WeeklySuggestionRepository weeklySuggestionRepository;
    /** Atlas 4.2 (sensitivity-gate): what a message Atlas starts may carry. */
    private final SensitivityGate gate;
    private final DailySummaryRepository dailySummaryRepository;
    private final PatternRepository patternRepository;
    private final ContextSnapshotAssembler contextSnapshotAssembler;
    private final KnowledgeFactService knowledgeFactService;
    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder llmCallContextHolder;
    private final PromptPersona promptPersona;
    private final ClosedWeekTotals closedWeekTotals;
    private final AiOutputStates states;
    private final PlatformTransactionManager transactions;
    /** Memória mindenhol S8 (mezo-eq85.8): same lazy idiom as the [Karakter] dossier's
     *  {@code ObjectProvider} in the other two generators — see {@code MemoirGenerator
     *  #memoryContextBlock}'s javadoc for the rationale. This generator has NO candidate/anchor
     *  list at all, so unlike the other two Task-8 surfaces it contributes no refs — only the
     *  rendered block text. */
    private final ObjectProvider<MemoryContextBlock> memoryContextBlock;

    /** mezo-eq85.8 fix round 2: this generator's own LLM-call feature/operation, used BOTH for
     *  the top-level {@code completeSmart} call in {@link #generate} AND (via {@link
     *  LlmCallContext#feature()}) for the memory-retrieval audit row in {@link #memoryBlock} —
     *  ONE constant, so the two labels cannot drift apart the way they did in fix round 1. Unlike
     *  its two siblings, {@code proactive_weekly} is NOT on
     *  {@code mezo.llm-log.budget.throttled-features}; the shared constant is still worth it
     *  purely so "what did the weekly suggestion cost" can be answered by grouping on feature. */
    private static final LlmCallContext CONTEXT = LlmCallContext.of(AiFeature.WEEKLY_SUGGESTION);

    /**
     * Generates (or returns the existing) suggestion for one ISO-Monday week; null = honest absence. The days are read
     * and the model answers before the row is saved; a failed read would end the transaction.
     */
    public WeeklySuggestionEntity generate(UUID userId, LocalDate weekStart) {
        WeeklySuggestionEntity existing = weeklySuggestionRepository
                .findByCreatedByAndWeekStart(userId, weekStart).orElse(null);
        if (existing != null) {
            return existing;
        }
        RenderedContext facts = facts(userId, weekStart);
        String prose = write(userId, weekStart, facts).orElse(null);
        return prose == null ? null : new TransactionTemplate(transactions).execute(status -> {
            WeeklySuggestionEntity suggestion = new WeeklySuggestionEntity();
            suggestion.setCreatedBy(userId);
            suggestion.setWeekStart(weekStart);
            into(suggestion, prose);
            WeeklySuggestionEntity saved = weeklySuggestionRepository.saveAndFlush(suggestion);
            states.written(userId, AiFeature.WEEKLY_SUGGESTION, weekStart, facts.fingerprint());
            return saved;
        });
    }

    static void into(WeeklySuggestionEntity suggestion, String prose) {
        suggestion.setProse(prose);
        suggestion.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
    }

    /** What happened in the week before the one that begins. */
    public RenderedContext facts(UUID userId, LocalDate weekStart) {
        return contextSnapshotAssembler.facts(AiFeature.WEEKLY_SUGGESTION, userId, weekStart.minusDays(1), gate.proactive());
    }

    /** Writes the suggestion and saves nothing; empty when the week before has no story or the answer is blank. */
    public Optional<String> write(UUID userId, LocalDate weekStart, RenderedContext facts) {
        String payload = gather(userId, weekStart, facts.text());
        if (payload == null) {
            log.debug("No prior-week summaries for {} before {} — no suggestion", userId, weekStart);
            return Optional.empty();
        }
        // mezo-eq85.8 fix round 2: CONTEXT is also the memory-retrieval feature in memoryBlock —
        // see its javadoc.
        String prose = llmCallContextHolder.runWith(CONTEXT,
                () -> companionLlm.completeSmart(promptPersona.render(userId, PROMPT), gate.startedByAtlas(payload)));
        if (prose == null || prose.isBlank()) {
            log.warn("Blank weekly-suggestion answer for {} week {} — nothing kept", userId, weekStart);
            return Optional.empty();
        }
        return Optional.of(prose.strip());
    }

    /** {@link #gather(UUID, LocalDate, String)} with the facts read now. */
    public String gather(UUID userId, LocalDate weekStart) {
        return gather(userId, weekStart, facts(userId, weekStart).text());
    }

    /** PURE-CODE prompt payload; null when the prior week (strictly before weekStart) is empty. */
    private String gather(UUID userId, LocalDate weekStart, String days) {
        List<DailySummaryEntity> priorWeek = dailySummaryRepository
                .findByCreatedByAndSummaryDateGreaterThanEqualOrderBySummaryDateDesc(
                        userId, weekStart.minusDays(7)).stream()
                .filter(s -> s.getSummaryDate().isBefore(weekStart))
                .toList();
        if (priorWeek.isEmpty()) {
            return null;
        }
        // oldest first with day names: newest first without a range, "the last two days" meant the first two
        String narratives = priorWeek.reversed().stream()
                .map(s -> "- " + FeedDays.head(s.getSummaryDate(), weekStart.plusDays(7)) + gate.startedByAtlas(userId, s))
                .collect(Collectors.joining("\n"));
        LocalDate from = weekStart.minusDays(7);
        LocalDate to = weekStart.minusDays(1);
        String facts = knowledgeFactService.renderPromptBlock(userId);
        // Memória mindenhol S8 (mezo-eq85.8): the same prior-week narratives that just built
        // `narratives` above ARE the memory query — the MemoirGenerator/WeeklyReviewGenerator
        // idiom, applied to the ONE week of daily-summary text this generator's gather has.
        String memoryQuery = firstChars(priorWeek.stream()
                .map(DailySummaryEntity::getNarrative).collect(Collectors.joining(" ")), 800)
                + "\na hét: " + weekStart;
        MemoryContextBlock.Rendered mem =
                memoryBlock(userId, weekStart.plusDays(6), memoryQuery, "generate", null);
        String patterns = patternRepository
                .findByCreatedByAndDeletedFalseOrderByLastDetectedAtDesc(userId).stream()
                // S6 (mezo-d6ivw.6): a forgotten observation never reaches a prompt again
                .filter(p -> !p.isForgotten() && !p.isSleepingCatalogPair())
                // mezo-r36n9: a retired row (true by construction, or about the system) is no pattern of his
                .filter(p -> !PatternEntity.STATUS_TRIVIAL.equals(p.getStatus()))
                .map(p -> "- " + p.getTitle() + " (státusz: " + p.getStatus() + ")")
                .collect(Collectors.joining("\n"));
        // mezo-ned9: ONE owner-local derivation feeds both dates on this path — `weekStart` is the
        // ISO Monday of LocalDate.now(MEDICATION_ZONE) at every site that mints it (WeeklySuggestionJob,
        // ProactiveWeeklySuggestionService), and the snapshot day below is that same owner-local today.
        // They therefore always agree on which week we are in; a default-zone `weekStart` against a
        // Budapest snapshot day put the snapshot OUTSIDE the selected week across Sunday->Monday.
        LocalDate ownerToday = LocalDate.now(MedicationCycleService.MEDICATION_ZONE);
        // no today blocks: today's empty diary and plan read as the week's pattern (mezo-r36n9.573)
        return "\n\nAMI MOST ÉRVÉNYES:\n" + contextSnapshotAssembler.standing(userId, ownerToday)
                + facts
                + mem.block()
                + "\n\nA LEZÁRT HÉT: " + from + " (" + FeedDays.weekday(from) + ") – " + to + " ("
                + FeedDays.weekday(to) + "), időrendben:\n" + narratives
                + "\n\nA LEZÁRT HÉT NAPLÓJA (minden, amit feljegyzett; ahol az összefoglaló eltér, ez az igaz):\n" + days
                + "\n\n" + closedWeekTotals.render(userId, from, to)
                + "A „testsúlycél” és az „edzésblokk” sorában álló hétszám a most kezdődő hété, nem a lezárté.\n"
                + (patterns.isBlank() ? "" : "\n\nMINTÁK:\n" + patterns);
    }

    /**
     * Memória mindenhol S8 (mezo-eq85.8): the {@code [Hosszú távú memória]} block for the
     * suggestion's own gather — same {@code WEEKLY_MEMOIR}/{@code deep=true} contract as {@code
     * MemoirGenerator}; see that class' {@code memoryBlock} javadoc for the fail-open rationale.
     */
    private MemoryContextBlock.Rendered memoryBlock(
            UUID userId, LocalDate asOf, String query, String operation, UUID entityId) {
        MemoryContextBlock block = memoryContextBlock.getIfAvailable();
        if (block == null) {
            return MemoryContextBlock.Rendered.EMPTY;
        }
        return block.render(userId, ConsumerPolicy.WEEKLY_MEMOIR, query, asOf, true,
                CONTEXT, entityId, gate.proactive()); // Atlas 4.2: not his own diary page
    }

    /** First {@code maxChars} characters of {@code text}, or the whole (possibly blank) string
     *  when it is shorter — the memory-query truncation every Part-B surface uses. */
    private static String firstChars(String text, int maxChars) {
        if (text == null) {
            return "";
        }
        return text.length() <= maxChars ? text : text.substring(0, maxChars);
    }
}
