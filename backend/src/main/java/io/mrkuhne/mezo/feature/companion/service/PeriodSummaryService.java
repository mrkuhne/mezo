package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import java.util.regex.Pattern;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.repository.PeriodSummaryRepository;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/**
 * W3.2 consolidation ladder (bd mezo-b3pp.13, spec §7.2): the rung generator. A finished WEEK is
 * condensed from that week's {@code daily_summary} narratives, a finished MONTH from that month's
 * {@code week} rungs — each in the {@link DailySummaryService} shape: PURE-CODE gather (dated
 * lines of already-generated prose) → ONE cheap-tier call that only condenses (NFR-M-4: never
 * derive and narrate in one step). The cheap tier is deliberate: nothing new is being reasoned
 * out here, prose is being shortened; the smart tier stays for real synthesis (memoir, quarterly).
 *
 * <p>Idempotent by {@code (created_by, granularity, period_start)}: an existing rung is returned
 * untouched and the model is NOT called again, so the job's backfill window can re-offer every
 * period on every run. A period with no source rows produces NO row (nothing to consolidate), and
 * an unusable (blank) answer produces no row either — an empty rung would shadow fine-grained
 * memory with nothing (IDENT-3).
 *
 * <p>Consolidation never deletes: the daily rows and their vectors stay exactly where they are
 * (spec §12); only ambient recall's coverage filter changes what it asks for.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class PeriodSummaryService {

    /** Prompt prefix the fake LLM dispatches on (the {@code SUMMARY_MARKER} precedent). */
    public static final String WEEKLY_MARKER = "HETI-KONSZOLIDACIO-FELADAT";
    /** Prompt prefix the fake LLM dispatches on. */
    public static final String MONTHLY_MARKER = "HAVI-KONSZOLIDACIO-FELADAT";

    private static final String WEEKLY_PROMPT = WEEKLY_MARKER + "\n"
            + "Sűrítsd az alábbi napi összefoglalókat EGY rövid (4-6 mondatos), múlt idejű, magyar "
            + "heti összefoglalóvá {{NÉV}} hetéről. Csak a megadott szövegekre támaszkodj, semmit ne "
            + "találj ki; a visszatérő mintákat és a hét ívét emeld ki, a napi felsorolást ne "
            + "ismételd meg. Közvetlen, társ-hangú fogalmazás.";

    private static final String MONTHLY_PROMPT = MONTHLY_MARKER + "\n"
            + "Sűrítsd az alábbi heti összefoglalókat EGY rövid (4-6 mondatos), múlt idejű, magyar "
            + "havi összefoglalóvá {{NÉV}} hónapjáról. Csak a megadott szövegekre támaszkodj, semmit "
            + "ne találj ki; a hónap ívét és a heteken átnyúló mintákat emeld ki. Közvetlen, "
            + "társ-hangú fogalmazás.";

    /** As tuned on Claude (mezo-r36n9.573): week by week; {@link #monthlyPrompt} fills the {@code %d}s from the rows. */
    private static final String CLAUDE_MONTHLY_PROMPT = MONTHLY_MARKER + "\n"
            + "Foglald össze az alábbi heti sorokat magyarul, múlt időben, tegezve, {{NÉV}} saját hónapjáról. "
            + "Csak a megadott szövegekre támaszkodj, semmit ne találj ki. Minden hétről a sorok sorrendjében "
            + "írj, a hét dátumával kezdve. Heti sorok száma: %d, ezért legfeljebb %d mondatot írj%s. "
            + "Bevezető és összegző mondat ne legyen.";

    private static final Locale HU = Locale.forLanguageTag("hu");
    private static final DateTimeFormatter MONTH_NAME = DateTimeFormatter.ofPattern("MMMM", HU);
    private static final Pattern WEEK_ROW = Pattern.compile("(?m)^- \\p{L}+ \\d{1,2}-(?:i|jei) hét: ");
    /** A row this long on average is a real weekly paragraph, worth two sentences. */
    private static final int LONG_ROW_CHARS = 250;
    private static final Pattern SENTENCE_BREAK = Pattern.compile("(?<=[.!?…])\\s+(?=[\\p{Lu}„])");
    private static final Pattern CLOSING = Pattern.compile(
            "végig|egész hónap|mindkét|a hónap (?:így|során)|összességében");
    private static final Pattern NAMES_A_DATE = Pattern.compile("\\d{1,2}-(?:i|jei|án|én)|(?:következő|utolsó|azon a|ezen a|múlt|első|második|harmadik|negyedik) héten");

    private final PeriodSummaryRepository periodSummaryRepository;
    private final DailySummaryRepository dailySummaryRepository;
    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder llmCallContextHolder;
    private final PromptPersona promptPersona;
    private final CompanionProperties properties;
    private final LearningPauseService learningPause;
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    private final org.springframework.beans.factory.ObjectProvider<
            io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery> staleRungs;
    private final io.mrkuhne.mezo.feature.companion.repository.MemorySynthesisStateQuery synthesisState;

    /**
     * The week rung for the ISO week starting at {@code weekStart} (a Monday). Returns the
     * existing row untouched, or {@code null} when the week carries no daily summaries.
     */
    @Transactional
    public PeriodSummaryEntity generateWeek(UUID userId, LocalDate weekStart) {
        PeriodSummaryEntity existing = periodSummaryRepository
                .findByCreatedByAndGranularityAndPeriodStart(
                        userId, PeriodSummaryEntity.GRANULARITY_WEEK, weekStart)
                .orElse(null);
        if (existing != null) {
            return existing;
        }
        String payload = weekPayload(userId, weekStart);
        if (payload == null) {
            log.debug("No daily summaries in week {} for {} — no weekly rung", weekStart, userId);
            return null;
        }
        return persist(userId, PeriodSummaryEntity.GRANULARITY_WEEK, weekStart,
                complete(userId, WEEKLY_PROMPT, payload, AiFeature.WEEKLY_SUMMARY), payload);
    }

    /**
     * Atlas 3.2 residual (mezo-r36n9.485.31): an EXISTING rung is replaced only after its successor was written. The
     * model is asked first; when it fails (the exception propagates and rolls everything back) or answers blank, the
     * old rung stays untouched. Only then the old row (with its canonical items and legacy vector) is removed and the
     * new one saved, with its ledger digest, in this one transaction. Returns the new rung, or {@code null} when
     * there is nothing to condense or the answer was unusable (the old rung, if any, is kept).
     */
    @Transactional
    public PeriodSummaryEntity regenerate(UUID userId, String granularity, LocalDate start) {
        boolean month = PeriodSummaryEntity.GRANULARITY_MONTH.equals(granularity);
        String payload = month ? monthPayload(userId, start) : weekPayload(userId, start);
        if (payload == null) {
            return null;
        }
        String text = complete(userId, month ? MONTHLY_PROMPT : WEEKLY_PROMPT, payload, month ? AiFeature.MONTHLY_SUMMARY : AiFeature.WEEKLY_SUMMARY);
        if (text == null || text.isBlank()) {
            log.warn("Unusable {} consolidation answer for {} period {} — the old rung stays", granularity, userId, start);
            return null;
        }
        staleRungs.ifAvailable(q -> {
            var period = new io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery.Period(granularity, start);
            q.hidePeriod(userId, period);
            q.dropStalePeriod(userId, period);
        });
        periodSummaryRepository.flush();
        return persist(userId, granularity, start, text, payload);
    }

    /** What the week rung is condensed from (its not paused days' summaries), or null when there is nothing. */
    @Transactional(readOnly = true)
    public String weekPayload(UUID userId, LocalDate weekStart) {
        LocalDate weekEnd = weekStart.plusDays(6);
        // mezo-rrjxe: belt for the daily-summary gate - a paused day never feeds a weekly rung
        var pausedDays = learningPause.pausedDays(userId, weekStart, weekEnd);
        List<String> lines = dailySummaryRepository
                .findByCreatedByAndSummaryDateBetweenOrderBySummaryDateDesc(userId, weekStart, weekEnd)
                .reversed()
                .stream()
                .filter(day -> !pausedDays.contains(day.getSummaryDate()))
                .map(day -> "- " + day.getSummaryDate() + ": " + day.getNarrative())
                .toList();
        return lines.isEmpty() ? null : "Hét: " + weekStart + " – " + weekEnd + "\n" + String.join("\n", lines);
    }

    /**
     * The month rung for the month starting at {@code monthStart} (the 1st) — condensed from the
     * WEEK rungs whose Monday falls inside the month. {@code null} when there are none, so the
     * ladder is built strictly bottom-up (a month can only exist above its weeks).
     */
    @Transactional
    public PeriodSummaryEntity generateMonth(UUID userId, LocalDate monthStart) {
        PeriodSummaryEntity existing = periodSummaryRepository
                .findByCreatedByAndGranularityAndPeriodStart(
                        userId, PeriodSummaryEntity.GRANULARITY_MONTH, monthStart)
                .orElse(null);
        if (existing != null) {
            return existing;
        }
        String payload = monthPayload(userId, monthStart);
        if (payload == null) {
            log.debug("No weekly rungs in month {} for {} — no monthly rung", monthStart, userId);
            return null;
        }
        return persist(userId, PeriodSummaryEntity.GRANULARITY_MONTH, monthStart,
                complete(userId, MONTHLY_PROMPT, payload, AiFeature.MONTHLY_SUMMARY), payload);
    }

    /** What the month rung is condensed from (the week rungs whose Monday falls in it), or null when there are none. */
    @Transactional(readOnly = true)
    public String monthPayload(UUID userId, LocalDate monthStart) {
        LocalDate monthEnd = monthStart.withDayOfMonth(monthStart.lengthOfMonth());
        List<String> lines = periodSummaryRepository
                .findByCreatedByAndGranularityAndPeriodStartBetweenOrderByPeriodStartAsc(
                        userId, PeriodSummaryEntity.GRANULARITY_WEEK, monthStart, monthEnd)
                .stream()
                .map(week -> "- " + weekLabel(week.getPeriodStart()) + ": " + week.getSummaryText())
                .toList();
        return lines.isEmpty() ? null : "Hónap: " + monthStart + " – " + monthEnd + "\n" + String.join("\n", lines);
    }

    private String complete(UUID userId, String prompt, String payload, AiFeature feature) {
        boolean weekByWeek = MONTHLY_PROMPT.equals(prompt) && properties.llm().claudeAnswers();
        String instructions = weekByWeek ? monthlyPrompt(payload) : prompt;
        String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(feature),
                () -> companionLlm.complete(promptPersona.render(userId, instructions), payload));
        return weekByWeek ? dropClosingSummary(answer, payload) : answer;
    }

    /** "november 9-i hét": the model read a week number and a wrong date out of the ISO form. */
    static String weekLabel(LocalDate monday) {
        int day = monday.getDayOfMonth();
        return monday.format(MONTH_NAME) + " " + day + (day == 1 ? "-jei" : "-i") + " hét";
    }

    static String monthlyPrompt(String payload) {
        int rows = rows(payload);
        boolean longRows = longRows(payload, rows);
        return String.format(HU, CLAUDE_MONTHLY_PROMPT, rows, maxSentences(payload),
                longRows ? " (egy hétről legfeljebb kettőt)" : "");
    }

    private static int rows(String payload) {
        return Math.max(1, (int) WEEK_ROW.matcher(payload).results().count());
    }

    private static boolean longRows(String payload, int rows) {
        return payload.length() / rows > LONG_ROW_CHARS;
    }

    private static int maxSentences(String payload) {
        int rows = rows(payload);
        return longRows(payload, rows) ? rows * 2 : rows;
    }

    /**
     * Drops an added closing sentence: the last one, when it names no week and either sums the month up in words the
     * rows never used, or is one more than the rows allow. Nothing else is touched.
     */
    static String dropClosingSummary(String answer, String payload) {
        if (answer == null) {
            return null;
        }
        String text = answer.strip();
        int count = 1;
        int cut = -1;
        int lastStart = 0;
        for (var breaks = SENTENCE_BREAK.matcher(text); breaks.find(); count++) {
            cut = breaks.start();
            lastStart = breaks.end();
        }
        if (cut < 0) {
            return text;
        }
        String last = text.substring(lastStart).toLowerCase(HU);
        if (NAMES_A_DATE.matcher(last).find()) {
            return text;
        }
        var closing = CLOSING.matcher(last);
        boolean summary = closing.find() && !payload.toLowerCase(HU).contains(closing.group());
        return summary || count > maxSentences(payload) ? text.substring(0, cut) : text;
    }

    /** No row for a blank answer — an empty rung would shadow real memory with nothing. */
    private PeriodSummaryEntity persist(UUID userId, String granularity, LocalDate periodStart,
                                        String text, String payload) {
        if (text == null || text.isBlank()) {
            log.warn("Unusable {} consolidation answer for {} period {} — no row",
                    granularity, userId, periodStart);
            return null;
        }
        if (atlas.forgetV2()) {
            // Atlas 1.3 self-heal: a rung a forget hid (soft-deleted) whose rewrite never ran — the async propagation
            // died mid-way — would block this insert forever (uq_period_summary is a full constraint). Drop it first.
            staleRungs.ifAvailable(q -> q.dropStalePeriod(userId,
                    new io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery.Period(granularity, periodStart)));
        }
        PeriodSummaryEntity entity = new PeriodSummaryEntity();
        entity.setCreatedBy(userId);
        entity.setGranularity(granularity);
        entity.setPeriodStart(periodStart);
        entity.setSummaryText(text.strip());
        PeriodSummaryEntity saved = periodSummaryRepository.saveAndFlush(entity);
        if (atlas.backgroundSynthesis()) {
            // Atlas 3.2: what this rung was condensed from, recorded with it (same transaction)
            synthesisState.record(userId, PeriodSummaryEntity.GRANULARITY_MONTH.equals(granularity)
                            ? io.mrkuhne.mezo.feature.companion.repository.MemorySynthesisStateQuery.STEP_MONTH
                            : io.mrkuhne.mezo.feature.companion.repository.MemorySynthesisStateQuery.STEP_WEEK,
                    periodStart.toString(),
                    io.mrkuhne.mezo.feature.companion.service.synthesis.SynthesisDigest.of(payload));
        }
        return saved;
    }
}
