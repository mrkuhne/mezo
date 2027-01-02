package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.api.dto.MeWeekDay;
import io.mrkuhne.mezo.api.dto.MeWeekResponse;
import io.mrkuhne.mezo.feature.appnotification.domain.AppNotificationKind;
import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationEmitter;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CharacterPromptSource;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextBlock;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.CurrentFactRule;
import io.mrkuhne.mezo.feature.companion.service.FactCardWording;
import io.mrkuhne.mezo.feature.companion.service.MeWeekService;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.service.AiOutputStates;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewDayNotesEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewDayNotesEnvelope.DayNote;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewHighlightsEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewHighlightsEnvelope.Highlight;
import io.mrkuhne.mezo.feature.proactive.repository.MemoirRepository;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.feature.proactive.repository.WeeklyReviewRepository;
import io.mrkuhne.mezo.feature.train.service.LoggedMovements;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.json.ModelJson;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Weekly review generator (Én/Heti, spec 2026-08-27 §5, bd mezo-p2tr) — the {@code
 * MemoirGenerator} idiom applied to the week's data instead of a single narrative: PURE-CODE
 * gather ({@link MeWeekService#week(UUID, LocalDate)}'s day rows + the week's confirmed pattern
 * events + newly-created facts + active life events + the week's memoir/predictions + the wider
 * context {@link WeeklyReviewContextSources} renders, plus a
 * numbered anchor-candidate list) → ONE SMART-tier call with a strict-JSON contract
 * {@code {summary, dayNotes, anchorIndexes, candidateFacts, wentWell?, watchOut?}} — highlights are model-SELECTED from
 * code-collected candidates, never invented. Empty week (no day carries any logged data) or an
 * unusable answer ⇒ NO row. Existing row ⇒ returned untouched, no second LLM call.
 *
 * <p>{@code wentWell} / {@code watchOut} (mezo-lhqw7) are the optional one-sentence hero lines of
 * the Én hub: stripped, blank or longer than 160 chars ⇒ null, and a numeral absent from the week
 * payload ({@link ProseNumberGuard}) ⇒ null. A rejected line never drops the review. The prompt
 * therefore asks for both lines WITHOUT digits (numbers spelled out or avoided): the guard only
 * knows the raw per-day tokens, so a legitimate aggregate ("5 napon", "átlag 7,5 óra") would be
 * rejected and the hero would fall back — the guard stays as the net for a model that ignores it.
 *
 * <p>{@code candidateFacts} is the round's one WRITE beyond the review row + its notification
 * (mezo-d20.7.6): the week's lessons, handed to {@link WeeklyLessonService} which bounds-checks,
 * dedupes and caps them onto the same {@code learned_fact} candidate flow chat extraction feeds.
 * No usable lesson ⇒ no candidate row, same no-placeholder rule as the review itself.
 *
 * <p>mezo-d20.7.7: every collected candidate now carries the id of the entity it came from, so a
 * persisted highlight is a REF and not just a chip label. That is the whole write side of the
 * highlight-feedback loop — the reading side ({@code HighlightCitationSourceAdapter}) derives
 * "cited in N of the last weeks" from the live review rows, so this generator gains no counter to
 * keep, nothing to decrement on regenerate, and no new failure mode.
 *
 * <p>The wider gather input (mezo-d20.7.8) is data ONLY: it adds no anchor candidates and no prompt
 * text. Anchor kinds stay {@code Pattern|Fact|LifeEvent|Memory} — the vocabulary
 * {@code WeeklyReviewHighlight.kind} documents in {@code api/openapi.yml} and the FE RefTag chips
 * render — so this slice is backend-only, and every candidate keeps costing DOUBLE tokens (its own
 * section plus the numbered list), which is exactly the budget argument for not minting more.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class WeeklyReviewGenerator {

    /** Prompt prefix the fake dispatches on — MIRRORED as a literal in FakeCompanionLlm. */
    public static final String WEEKLY_REVIEW_MARKER = "HETI-ELEMZES-FELADAT";

    /** mezo-r36n9.458: the Free tier's short review. */
    private static final String SHORT_SUFFIX = "\nRÖVID VÁLTOZAT: az összefoglaló legfeljebb 5 mondat, napi jegyzet "
            + "csak a legfontosabb 2 naphoz.";

    private static final String PROMPT = WEEKLY_REVIEW_MARKER + "\n"
            + "Elemezd {{NÉV}} hetét KIZÁRÓLAG a megadott adatokból: mi ment jól, mi tört meg, milyen "
            + "összefüggés látszik a napok között. Társ-hangnem, nem jelentés; számot kitalálni tilos; "
            + "gyógyszer-adagolást érintő javaslat tilos. Minden adatot tartalmazó naphoz írj 1-2 mondatos "
            + "megjegyzést. A candidateFacts a hét TANULSÁGAI: tartós, a felhasználóra ({{NÉV}}) vonatkozó megállapítás, "
            + "amit a napokon átnyúló összefüggésből olvasol ki. Jelöltet KIZÁRÓLAG a fent megadott napi "
            + "adatokból következtethetsz — külső tudásból, feltételezésből vagy egyetlen napból nem. "
            + "A MINTA-ESEMÉNYEK és az ÚJ TÉNYEK tartalmát ne mondd vissza jelöltként: azokra {{NÉV}} már külön "
            + "válaszolt vagy válaszol. A text " + FactCardWording.STATEMENT_RULES + " Az evidence egy rövid, "
            + "tegező mondat arról, mit láttál és mely napokon (például: „Kedden és csütörtökön is éjfél után "
            + "feküdtél le.”), belső elnevezés, mintanév és jel nélkül. "
            + "Ha nincs ilyen összefüggés, a candidateFacts üres tömb; kitalált jelölt tilos. "
            + "Az ÉLETCÉLOK blokk nyilait a motor számolta ki: MAGYARÁZD őket a hét adataival, "
            + "de sose számold újra és sose mondj velük ellentétes irányt. "
            + "Az owner a csapat azon tagja, akihez a tény tartozik: szunya = alvás, mocor = mozgás/edzés, "
            + "falat = étkezés, deru = közérzet és test, mezo = élet és minden más. "
            + "A \"wentWell\" egyetlen rövid mondat arról, mi ment a legjobban a héten; a \"watchOut\" "
            + "egyetlen rövid mondat arról, mire érdemes a jövő héten figyelni. Számjegyet egyik "
            + "mondatba se írj: a számokat betűvel írd ki, vagy fogalmazz szám nélkül. Mindkettő csak az "
            + "adatokból következhet, ítélkezés nélkül; ha nincs miről írni, hagyd ki a kulcsot. "
            + "Válaszolj KIZÁRÓLAG szigorú JSON-nal: {\"summary\": \"a heti elemzés szövege\", "
            + "\"dayNotes\": [{\"date\": \"YYYY-MM-DD\", \"note\": \"...\"}], "
            + "\"anchorIndexes\": [a felhasznált HORGONY-JELÖLTEK sorszámai], "
            + "\"candidateFacts\": [{\"text\": \"...\", \"category\": \"train|fuel|health|life\", "
            + "\"evidence\": \"mire épül\", \"owner\": \"szunya|mocor|falat|deru|mezo\"}], "
            + "\"wentWell\": \"egy rövid mondat\", \"watchOut\": \"egy rövid mondat\"}";

    /** A fact highlight's label width; a longer sentence is cut there. */
    static final int FACT_LABEL_MAX = 80;

    private final WeeklyReviewRepository weeklyReviewRepository;
    /** Atlas 4.2 (sensitivity-gate): what a message Atlas starts may carry. */
    private final SensitivityGate gate;
    private final MeWeekService meWeekService;
    private final ContextSnapshotAssembler snapshot;
    private final AiOutputStates states;
    private final PlatformTransactionManager transactions;
    private final PatternEventRepository patternEventRepository;
    private final PatternRepository patternRepository;
    private final KnowledgeFactRepository knowledgeFactRepository;
    private final GraphNodeRepository graphNodeRepository;
    private final MemoirRepository memoirRepository;
    private final PredictionRepository predictionRepository;
    private final DailySummaryRepository dailySummaryRepository;
    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder llmCallContextHolder;
    private final ObjectMapper objectMapper;
    private final AppNotificationEmitter appNotificationEmitter;
    private final WeeklyLessonService weeklyLessonService;
    private final WeeklyReviewContextSources contextSources;
    /** mezo-1gim.11 — the [Karakter] dossier block; absent (null) unless CHARACTER_SWITCH + COMPANION_SWITCH are both on. */
    private final ObjectProvider<CharacterPromptSource> characterPromptSource;
    private final PromptPersona promptPersona;
    private final LearningPauseService learningPause;
    /** Memória mindenhol S8 (mezo-eq85.8): same lazy idiom as {@link #characterPromptSource} —
     *  see {@code MemoirGenerator#memoryContextBlock}'s javadoc for the rationale. */
    private final ObjectProvider<MemoryContextBlock> memoryContextBlock;
    private final MemoryFence fence;
    private final CurrentFactRule currentFactRule;

    /** mezo-eq85.8 fix round 2: this generator's own LLM-call feature/operation, used BOTH for the
     *  top-level {@code completeSmart} call in {@link #generate} AND (via {@link
     *  LlmCallContext#feature()}) for the memory-retrieval audit row in {@link #memoryBlock} — ONE
     *  constant, so the two labels cannot drift apart the way they did in fix round 1.
     *  {@code proactive_weekly_review} sits on {@code mezo.llm-log.budget.throttled-features} in
     *  {@code application.yml}, so a throttled account has this surface's retrieval suspended
     *  along with the surface itself — see {@code MemoirGenerator#CONTEXT}'s javadoc and
     *  {@code MemoirGeneratorMemoryIT} for the end-to-end proof of the sibling surface. */
    private static final LlmCallContext CONTEXT =
            LlmCallContext.of(AiFeature.WEEKLY_REVIEW);

    /** Hero-line cap, in characters (mezo-lhqw7). */
    private static final int HERO_LINE_MAX = 160;

    /** Dates and clock times: numbers of the week that no sentence about it may lean on. */
    private static final Pattern WHEN = Pattern.compile("\\d{4}-\\d{2}-\\d{2}|\\b\\d{1,2}:\\d{2}\\b");

    /** {@code weekFacts} is the NARROW grounding text for the hero lines' number guard: only this
     *  week's own logged/measured data, see {@link #gather}. {@code payload} is what the model sees. */
    public record WeeklyReviewGather(String payload, List<Highlight> candidates, String weekFacts) {
    }

    record ParsedDayNote(String date, String note) {
    }

    record ParsedCandidate(String text, String category, String evidence, String owner) {
    }

    /** {@code wentWell}/{@code watchOut} stay raw {@link JsonNode}s so a non-string value costs only
     *  that line, never the whole review ({@link #heroLineOf}). */
    record ParsedReview(String summary, List<ParsedDayNote> dayNotes, List<Integer> anchorIndexes,
            List<ParsedCandidate> candidateFacts, JsonNode wentWell, JsonNode watchOut) {
    }

    /** Hero sentence hygiene (mezo-lhqw7): absence beats a placeholder. A rejected line never
     *  drops the review — only a blank summary does. */
    static String heroLineOf(JsonNode node, String grounding) {
        return node != null && node.isString() ? heroLine(node.asString(), grounding) : null;
    }

    static String heroLine(String raw, String grounding) {
        if (raw == null) return null;
        String text = raw.strip();
        if (text.isEmpty() || text.length() > HERO_LINE_MAX) return null;
        return ProseNumberGuard.grounded(text, grounding) ? text : null;
    }

    /** A review that is written and not saved. */
    public record Review(String summary, String wentWell, String watchOut, WeeklyReviewDayNotesEnvelope dayNotes,
            WeeklyReviewHighlightsEnvelope highlights, List<WeeklyLessonService.LessonProposal> lessons) {

        void into(WeeklyReviewEntity review) {
            review.setSummary(summary);
            review.setWentWell(wentWell);
            review.setWatchOut(watchOut);
            review.setDayNotes(dayNotes);
            review.setHighlights(highlights);
            review.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        }
    }

    public WeeklyReviewEntity generate(UUID userId, LocalDate weekStart) {
        return generate(userId, weekStart, false);
    }

    /**
     * mezo-r36n9.458: {@code shortVariant} = the Free tier's review — the cheap model, at most five sentences. The week
     * is read and the model answers before the transaction opens; a failed read would end it.
     */
    public WeeklyReviewEntity generate(UUID userId, LocalDate weekStart, boolean shortVariant) {
        WeeklyReviewEntity existing = weeklyReviewRepository
                .findByCreatedByAndWeekStart(userId, weekStart).orElse(null);
        if (existing != null) {
            return existing;
        }
        RenderedContext facts = facts(userId, weekStart);
        Review review = write(userId, weekStart, shortVariant, facts).orElse(null);
        return review == null ? null : new TransactionTemplate(transactions)
                .execute(status -> save(userId, weekStart, review, facts));
    }

    /** His own button: the full review anew, in place of the stored one and the lessons he has not decided on. */
    public WeeklyReviewEntity regenerate(UUID userId, LocalDate weekStart) {
        RenderedContext facts = facts(userId, weekStart);
        Review review = write(userId, weekStart, false, facts).orElse(null);
        return review == null ? null : new TransactionTemplate(transactions).execute(status -> {
            weeklyReviewRepository.findByCreatedByAndWeekStart(userId, weekStart)
                    .ifPresent(weeklyReviewRepository::delete);
            weeklyReviewRepository.flush();
            // mezo-d20.7.6: the STILL-OPEN weekly candidates are archived with the review they came
            // with; the DECIDED ones stay — a regeneration must never silently undo a user decision
            // (nor orphan the knowledge fact an accept already minted).
            weeklyLessonService.archiveOpen(userId, weekStart);
            return save(userId, weekStart, review, facts);
        });
    }

    /** What happened in the week. */
    public RenderedContext facts(UUID userId, LocalDate weekStart) {
        return snapshot.facts(AiFeature.WEEKLY_REVIEW, userId, weekStart.plusDays(6), gate.proactive());
    }

    /** Writes the review and saves nothing; empty when the week has no data or the answer cannot be used. */
    public Optional<Review> write(UUID userId, LocalDate weekStart, boolean shortVariant, RenderedContext facts) {
        if (learningPause.allDaysPaused(userId, weekStart, weekStart.plusDays(6))) {
            // mezo-rrjxe ("Most ne tanulj"): only a week that is paused end to end gets no review; a partly
            // paused week keeps its other days (the common source leaves the paused days' facts out)
            log.info("Week {} of user {} is paused end to end - no weekly review", weekStart, userId);
            return Optional.empty();
        }
        WeeklyReviewGather gather = gather(userId, weekStart, facts.text());
        if (gather == null) {
            log.debug("No logged data in week {} for {} — no weekly review", weekStart, userId);
            return Optional.empty();
        }
        // mezo-eq85.8 fix round 2: CONTEXT is also the memory-retrieval feature in memoryBlock —
        // see its javadoc.
        String answer = llmCallContextHolder.runWith(CONTEXT,
                () -> shortVariant
                        ? companionLlm.complete(promptPersona.render(userId, PROMPT + SHORT_SUFFIX), gate.startedByAtlas(gather.payload()))
                        : companionLlm.completeSmart(promptPersona.render(userId, PROMPT), gate.startedByAtlas(gather.payload())));
        ParsedReview parsed = parse(answer);
        if (parsed == null || parsed.summary() == null || parsed.summary().isBlank()) {
            log.warn("Unusable weekly review answer for {} week {} — nothing kept", userId, weekStart);
            return Optional.empty();
        }
        return Optional.of(new Review(parsed.summary().strip(),
                heroLineOf(parsed.wentWell(), gather.weekFacts()), heroLineOf(parsed.watchOut(), gather.weekFacts()),
                new WeeklyReviewDayNotesEnvelope(resolveDayNotes(parsed.dayNotes(), weekStart),
                        shortVariant ? Boolean.TRUE : null),
                new WeeklyReviewHighlightsEnvelope(resolveHighlights(parsed.anchorIndexes(), gather.candidates())),
                toProposals(parsed.candidateFacts())));
    }

    private WeeklyReviewEntity save(UUID userId, LocalDate weekStart, Review written, RenderedContext facts) {
        WeeklyReviewEntity review = new WeeklyReviewEntity();
        review.setCreatedBy(userId);
        review.setWeekStart(weekStart);
        written.into(review);
        WeeklyReviewEntity saved = weeklyReviewRepository.saveAndFlush(review);
        states.written(userId, AiFeature.WEEKLY_REVIEW, weekStart, facts.fingerprint());
        // "A hét tanulságai" (mezo-d20.7.6): the round PROPOSES onto the existing candidate flow —
        // bounds-checked, deduped and capped inside the service, and deliberately WITHOUT a
        // per-candidate FACT_CANDIDATE notification (the WEEKLY_REVIEW_READY below already speaks).
        int lessons = weeklyLessonService.propose(userId, weekStart, written.lessons());
        if (lessons > 0) {
            log.debug("Weekly review {} for {} proposed {} knowledge candidate(s)", weekStart, userId, lessons);
        }
        appNotificationEmitter.emit(userId, AppNotificationKind.WEEKLY_REVIEW_READY,
                "Elkészült a heti elemzés",
                gate.notice(firstSentence(saved.getSummary()), SensitivityGate.OPEN_APP),
                AppNotificationKind.WEEKLY_REVIEW_READY.deeplink() + "?start=" + weekStart,
                saved.getId(),
                "weekly_review_ready:" + weekStart);
        return saved;
    }

    /** {@link #gather(UUID, LocalDate, String)} with the facts read now. */
    public WeeklyReviewGather gather(UUID userId, LocalDate weekStart) {
        return gather(userId, weekStart, facts(userId, weekStart).text());
    }

    /** PURE-CODE payload; null when NO day in the week carries any logged data. */
    private WeeklyReviewGather gather(UUID userId, LocalDate weekStart, String journal) {
        LocalDate weekEnd = weekStart.plusDays(6);
        MeWeekResponse week = meWeekService.week(userId, weekStart);
        boolean anyData = week.getDays().stream().anyMatch(WeeklyReviewGenerator::hasLoggedData);
        if (!anyData) {
            return null;
        }

        List<Highlight> candidates = new ArrayList<>();
        StringBuilder payload = new StringBuilder("A HÉT NAPJAI (" + weekStart + " – " + weekEnd + "):\n");
        // The hero lines' number guard grounds on THIS text, not on the whole payload: only the
        // week's own logged/measured data. IN: day lines, pattern events, new facts, life events,
        // the wider-context sections. OUT: header, [Karakter] dossier, memoir title, predictions,
        // the long-term memory block (other weeks) and the numbered HORGONY-JELÖLTEK list — their
        // small integers would ground almost any invented count. Dates and clock times are stripped at the end.
        StringBuilder weekFacts = new StringBuilder();
        for (MeWeekDay day : week.getDays()) {
            String line = MeWeekService.renderDayLine(day);
            payload.append(line).append('\n');
            weekFacts.append(line).append('\n');
        }
        payload.append("\nA HÉT NAPLÓJA (minden, amit feljegyzett):\n").append(journal).append('\n');
        weekFacts.append(journal).append('\n');

        Instant since = WeeklyReviewWeekWindow.since(weekStart);
        Instant until = WeeklyReviewWeekWindow.until(weekEnd);

        // S6 (mezo-d6ivw.6): a forgotten observation's in-week events never reach the prompt
        List<PatternEventEntity> patternEvents =
                WeeklyReviewWeekWindow.patternEvents(patternEventRepository, userId, since, until).stream()
                        .filter(event -> patternRepository.findByIdAndCreatedByAndDeletedFalse(event.getPatternId(), userId)
                                .map(p -> !p.isForgotten()).orElse(true))
                        .toList();
        if (!patternEvents.isEmpty()) {
            payload.append("\nMINTA-ESEMÉNYEK A HÉTEN:\n");
            for (PatternEventEntity event : patternEvents) {
                String title = patternRepository.findByIdAndCreatedByAndDeletedFalse(event.getPatternId(), userId)
                        .map(PatternEntity::getTitle).orElse("Ismeretlen minta");
                String eventLine = "- " + title + " (" + event.getKind() + ")\n";
                payload.append(eventLine);
                weekFacts.append(eventLine);
                // mezo-d20.7.7: the candidate carries the PATTERN's id, not the event's — a
                // citation is about the pattern, and two events in one week are one pattern.
                candidates.add(new Highlight(Highlight.KIND_PATTERN, title, event.getPatternId()));
            }
        }

        List<KnowledgeFactEntity> facts =
                currentFacts(WeeklyReviewWeekWindow.facts(knowledgeFactRepository, userId, since, until));
        if (!facts.isEmpty()) {
            payload.append("\nÚJ TÉNYEK:\n");
            for (KnowledgeFactEntity fact : facts) {
                String label = truncate(fact.getFactText(), FACT_LABEL_MAX);
                payload.append("- ").append(label).append('\n');
                weekFacts.append(label).append('\n');
                candidates.add(new Highlight(Highlight.KIND_FACT, label, fact.getId()));
            }
        }
        payload.append(characterBlock(userId));

        List<GraphNodeEntity> lifeEvents =
                WeeklyReviewWeekWindow.lifeEvents(graphNodeRepository, userId, weekStart, weekEnd);
        if (!lifeEvents.isEmpty()) {
            payload.append("\nÉLETESEMÉNYEK:\n");
            for (GraphNodeEntity node : lifeEvents) {
                payload.append("- ").append(node.getTitle()).append('\n');
                weekFacts.append(node.getTitle()).append('\n');
                candidates.add(new Highlight(Highlight.KIND_LIFE_EVENT, node.getTitle(), node.getId()));
            }
        }

        memoirRepository.findByCreatedByAndWeekStart(userId, weekStart).ifPresent(memoir -> {
            payload.append("\nHETI MEMOÁR: ").append(memoir.getTitle()).append('\n');
            candidates.add(new Highlight(Highlight.KIND_MEMORY, weekStart.toString(), memoir.getId()));
        });

        List<PredictionEntity> predictions = predictionRepository.findByCreatedByAndWeekStartAndExpertKeyIsNull(userId, weekStart);
        if (!predictions.isEmpty()) {
            payload.append("\nPREDIKCIÓK:\n");
            for (PredictionEntity prediction : predictions) {
                payload.append("- ").append(prediction.getTitle())
                        .append(" [").append(prediction.getStatus()).append("]\n");
            }
        }

        // The WIDER context (mezo-d20.7.8): running experiments, mentions, the medication cycle and the week's
        // consolidated narrative. Deliberately contributes NO anchor candidates — see the section below and
        // WeeklyReviewContextSources' javadoc.
        String wider = contextSources.render(userId, weekStart, weekEnd, since, until);
        payload.append(wider);
        weekFacts.append(wider);

        // Memória mindenhol S8 (mezo-eq85.8): the week's own narratives ARE the query — same
        // idiom as MemoirGenerator's memory query, over this generator's own daily-summary read
        // (this class had no DailySummaryRepository dependency before this).
        List<DailySummaryEntity> weekSummaries = dailySummaryRepository
                .findByCreatedByAndSummaryDateGreaterThanEqualOrderBySummaryDateDesc(userId, weekStart)
                .stream()
                .filter(s -> !s.getSummaryDate().isAfter(weekEnd))
                .toList();
        String memoryQuery = firstChars(weekSummaries.stream()
                .map(DailySummaryEntity::getNarrative).collect(Collectors.joining(" ")), 800)
                + "\na hét: " + weekStart;
        MemoryContextBlock.Rendered mem = memoryBlock(userId, weekEnd, memoryQuery, "generate", null);
        payload.append(mem.block());
        candidates.addAll(memoryHighlightCandidates(mem));

        payload.append("\nHORGONY-JELÖLTEK (az anchorIndexes ezekre mutat):\n");
        for (int i = 0; i < candidates.size(); i++) {
            payload.append(i).append(": [").append(candidates.get(i).kind()).append("] ")
                    .append(candidates.get(i).label()).append('\n');
        }
        return new WeeklyReviewGather(payload.toString(), candidates,
                WHEN.matcher(weekFacts).replaceAll(""));
    }

    /** mezo-1gim.11: the [Karakter] dossier's contribution — "" when the bean is absent (either
     *  switch off) or the dossier has nothing worth injecting. */
    private String characterBlock(UUID userId) {
        CharacterPromptSource source = characterPromptSource.getIfAvailable();
        return source == null ? "" : fence.wrap("Karakter", source.render(userId, gate.proactive()));
    }

    /**
     * Memória mindenhol S8 (mezo-eq85.8): the {@code [Hosszú távú memória]} block for the review's
     * OWN week — same {@code WEEKLY_MEMOIR}/{@code deep=true} contract as {@code MemoirGenerator};
     * see that class' {@code memoryBlock} javadoc for the fail-open rationale.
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

    /** {@link MemoryContextBlock.Rendered#refs()} mapped to this class' three-component {@link
     *  Highlight} shape. {@code refId} is a {@link UUID}; a ref whose {@code id()} is not a valid
     *  UUID is SKIPPED rather than throwing (mezo-eq85.8, task-8 codebase notes) — an
     *  unparseable id would break the {@code refId} contract every other highlight satisfies, and
     *  losing one candidate costs far less than a broken week. */
    private static List<Highlight> memoryHighlightCandidates(MemoryContextBlock.Rendered mem) {
        List<Highlight> highlights = new ArrayList<>();
        for (var ref : mem.refs()) {
            UUID refId;
            try {
                refId = UUID.fromString(ref.id());
            } catch (IllegalArgumentException | NullPointerException e) {
                continue;
            }
            highlights.add(new Highlight(ref.kind(), ref.label(), refId));
        }
        return highlights;
    }

    /** First {@code maxChars} characters of {@code text}, or the whole (possibly blank) string
     *  when it is shorter — the memory-query truncation every Part-B surface uses. */
    private static String firstChars(String text, int maxChars) {
        if (text == null) {
            return "";
        }
        return text.length() <= maxChars ? text : text.substring(0, maxChars);
    }

    private static boolean hasLoggedData(MeWeekDay day) {
        return day.getKcal() != null || day.getSleepMin() != null
                || (day.getCheckinCount() != null && day.getCheckinCount() > 0)
                || (day.getWorkoutCount() != null && day.getWorkoutCount() > 0);
    }

    /** Atlas 1.1 ({@code current-rule}): a replaced, ended or muted fact is not one of the week's new facts. */
    private List<KnowledgeFactEntity> currentFacts(List<KnowledgeFactEntity> facts) {
        return currentFactRule.keepCurrent(facts).stream()
                .filter(fact -> !currentFactRule.on() || fact.isIncludeInPrompt()).toList();
    }

    private static String truncate(String text, int maxLen) {
        if (text == null) {
            return "";
        }
        return text.length() <= maxLen ? text : text.substring(0, maxLen);
    }

    private static String firstSentence(String text) {
        int dot = text.indexOf('.');
        return dot >= 0 ? text.substring(0, dot + 1).strip() : text.strip();
    }

    private ParsedReview parse(String answer) {
        if (answer == null) {
            return null;
        }
        int start = answer.indexOf('{');
        int end = answer.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return null;
        }
        try {
            return ModelJson.readValue(objectMapper, answer.substring(start, end + 1), ParsedReview.class);
        } catch (Exception e) {
            log.warn("Weekly review answer failed to parse: {}", AnswerLog.failure(e));
            return null;
        }
    }

    private List<DayNote> resolveDayNotes(List<ParsedDayNote> dayNotes, LocalDate weekStart) {
        if (dayNotes == null) {
            return List.of();
        }
        LocalDate weekEnd = weekStart.plusDays(6);
        List<DayNote> resolved = new ArrayList<>();
        for (ParsedDayNote note : dayNotes) {
            if (note == null || note.date() == null || note.note() == null) {
                continue;
            }
            LocalDate date;
            try {
                date = LocalDate.parse(note.date());
            } catch (Exception e) {
                continue;
            }
            if (date.isBefore(weekStart) || date.isAfter(weekEnd)) {
                continue;
            }
            resolved.add(new DayNote(date, note.note()));
        }
        return resolved;
    }

    private static List<WeeklyLessonService.LessonProposal> toProposals(List<ParsedCandidate> candidates) {
        if (candidates == null) {
            return List.of();
        }
        return candidates.stream()
                .filter(c -> c != null)
                .map(c -> new WeeklyLessonService.LessonProposal(c.text(), c.category(), c.evidence(), c.owner()))
                .toList();
    }

    private List<Highlight> resolveHighlights(List<Integer> indexes, List<Highlight> candidates) {
        if (indexes == null) {
            return List.of();
        }
        return indexes.stream()
                .filter(i -> i != null && i >= 0 && i < candidates.size())
                .distinct()
                .map(candidates::get)
                .toList();
    }
}
