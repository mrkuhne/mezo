package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.feature.appnotification.domain.AppNotificationKind;
import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationEmitter;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.service.synthesis.SynthesisDigest;
import io.mrkuhne.mezo.feature.companion.tools.FuelModeText;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.medication.repository.MedicationRepository;
import io.mrkuhne.mezo.feature.medication.service.MedicationCycleService;
import io.mrkuhne.mezo.feature.medication.service.dto.MedicationCycle;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.util.EnumSet;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * V2.2 narrative memory generator: one FINISHED day from the common source (mezo-r36n9.585: every kind of log, the
 * same lines every other AI text reads) plus the day's worked-out totals, then one cheap-tier {@link CompanionLlm} call
 * turns it into a short narrative persisted as {@code daily_summary}. What goes in = pure code, narrative = pure LLM
 * (NFR-M-4: never both in one step). A day he logged nothing for produces NO summary (nothing to remember); an existing
 * summary is returned untouched (idempotent — the LLM is not called again).
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class DailySummaryService {

    /** The form of the change stamp behind {@link #inputDigest}; raise it when the stamp is built another way. */
    static final String DIGEST_FORM = "3:";

    /** Prompt prefix the fake LLM dispatches on (the EXTRACTION_MARKER precedent). */
    public static final String SUMMARY_MARKER = "NAPI-ÖSSZEFOGLALÓ-FELADAT";

    /** What is there without him doing anything: a day with nothing else is not a day to remember. */
    private static final Set<FactType> COMES_BY_ITSELF = EnumSet.of(FactType.PLANNED_SESSION, FactType.SPORT_EVENT,
        FactType.CALENDAR_EVENT, FactType.DAILY_METRIC, FactType.NEEDS, FactType.HABIT, FactType.DAY_ADJUSTMENT,
        FactType.RECOVERY);

    private static final String NARRATIVE_PROMPT = SUMMARY_MARKER + "\n"
            + "Írj rövid (3-5 mondatos), múlt idejű, magyar összefoglalót {{NÉV}} napjáról az alábbi "
            + "tényadatokból. Csak a megadott adatokra támaszkodj, semmit ne találj ki; a számokat "
            + "őrizd meg pontosan. Egyes szám harmadik személy helyett közvetlen, társ-hangú "
            + "fogalmazás (\"kemény leg-day volt\", nem \"a felhasználó edzett\").";

    private final DailySummaryRepository dailySummaryRepository;
    private final CompanionLlm companionLlm;
    private final ContextSnapshotAssembler contexts;
    private final FuelDayService fuelDayService;
    private final MedicationRepository medicationRepository;
    private final MedicationCycleService medicationCycleService;
    private final LlmCallContextHolder llmCallContextHolder;
    private final AppNotificationEmitter appNotificationEmitter;
    private final PromptPersona promptPersona;
    private final LearningPauseService learningPause;
    private final AtlasMemoryProperties atlas;
    private final PlatformTransactionManager transactionManager;

    /**
     * Atlas 3.2 ({@code background-synthesis}): the stamp of what was LOGGED for the day, or null for a day with
     * nothing logged. The nightly refresh compares it with the one stored on the summary: a difference is late data
     * (something logged, edited or removed for that day after its summary was written). It follows the day's own
     * records only — not the model's whole input: the nutrition target and the medication's phase are computed "as of
     * now" for a past day, and the watch goes on correcting its totals, so either would make every day of the window
     * look changed, night after night.
     *
     * <p>It starts with the {@link #DIGEST_FORM} it was built in (mezo-r36n9.585): older stamps are taken stock of again
     * instead of looking like late data.
     *
     * @throws SystemRuntimeErrorException when a part of the day cannot be read: that is not a day without logs
     */
    public String inputDigest(UUID userId, LocalDate date) {
        RenderedContext day = day(userId, date);
        return somethingLogged(day) ? stamp(day) : null;
    }

    /** A stored digest that can be compared with today's: same form of the stamp. */
    public static boolean isCurrentForm(String digest) {
        return digest != null && digest.startsWith(DIGEST_FORM);
    }

    /**
     * Generates (or returns the existing) summary for one finished day. Returns null for a day without logs. The caller
     * (nightly job) pairs a non-null result with the embed writer — returning the EXISTING row lets a failed embedding
     * self-heal on the next run. Not transactional as a whole: the day is read, and the model answers, before the
     * transaction that saves opens.
     */
    public DailySummaryEntity generate(UUID userId, LocalDate date) {
        // mezo-rrjxe ("Most ne tanulj"): a local day touched by a pause gets no summary - ever, whatever the
        // look-back window (the day rule is over-inclusive on purpose; the numbers stay in their own screens)
        if (learningPause.isPausedDay(userId, date)) {
            log.info("Paused day {} for user {} - no daily summary", date, userId);
            return null;
        }
        DailySummaryEntity existing = dailySummaryRepository
                .findByCreatedByAndSummaryDate(userId, date).orElse(null);
        if (existing != null) {
            return existing;
        }
        RenderedContext day = day(userId, date);
        if (!somethingLogged(day)) {
            log.debug("Nothing logged for {} on {} — no summary", userId, date);
            return null;
        }
        String input = "Dátum: " + date + "\n" + workedOut(userId, date) + day.text();
        String narrative = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.DAILY_SUMMARY),
                () -> companionLlm.complete(promptPersona.render(userId, NARRATIVE_PROMPT), input));
        if (atlas.backgroundSynthesis() && (narrative == null || narrative.isBlank())) {
            // Atlas 3.2 residual (mezo-r36n9.485.31): a blank answer is not a summary — storing it with a matching
            // digest would mark the day "up to date" for good. Nothing is saved, so the next night asks again.
            log.warn("Blank daily-summary answer for {} on {} — nothing stored, the next night retries", userId, date);
            return null;
        }
        // Atlas 3.2: the stamp of what this narrative was written from, not of what is there by the time it is saved
        return new TransactionTemplate(transactionManager).execute(status ->
                save(userId, date, narrative, atlas.backgroundSynthesis() ? stamp(day) : null));
    }

    private DailySummaryEntity save(UUID userId, LocalDate date, String narrative, String stamp) {
        DailySummaryEntity summary = new DailySummaryEntity();
        summary.setCreatedBy(userId);
        summary.setSummaryDate(date);
        summary.setNarrative(narrative);
        summary.setInputDigest(stamp);
        DailySummaryEntity saved = dailySummaryRepository.saveAndFlush(summary);
        appNotificationEmitter.emit(userId, AppNotificationKind.MEMORY_NOTE,
                "Napi összefoglaló kész",
                "A(z) " + date + " nap emléke megírva és beágyazva a memóriába.",
                AppNotificationKind.MEMORY_NOTE.deeplink(), saved.getId(),
                "memory_note:" + date);
        return saved;
    }

    /** Everything he logged, the private kinds too: whoever tells the summary later filters it by its own label. */
    private RenderedContext day(UUID userId, LocalDate date) {
        RenderedContext day = contexts.facts(AiFeature.DAILY_SUMMARY, userId, date, OpenAreas.ALL);
        if (!day.complete()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("COMPANION_DAY_UNREADABLE").build());
        }
        return day;
    }

    private static boolean somethingLogged(RenderedContext day) {
        return !COMES_BY_ITSELF.containsAll(day.included().keySet());
    }

    private static String stamp(RenderedContext day) {
        return DIGEST_FORM + SynthesisDigest.of(day.fingerprint()).substring(DIGEST_FORM.length());
    }

    /** The day's totals next to its records: the model is not to add up what the app already knows. */
    private String workedOut(UUID userId, LocalDate date) {
        return fuel(userId, date) + medicationCycle(userId, date);
    }

    private String fuel(UUID userId, LocalDate date) {
        FuelDayResponse day = fuelDayService.getDay(userId, date);
        if (day.getMeals().isEmpty()) {
            return "";
        }
        String kcal = ToolText.num(day.getConsumed().getKcal());
        String protein = ToolText.num(day.getConsumed().getP());
        // Kihagyás S3: a kímélő day has no judged target — what was eaten, with the shared tag.
        boolean judged = !FuelModeText.isUnjudged(day);
        return "Étkezés összesen: " + kcal + (judged ? "/" + ToolText.num(day.getTargets().getKcal()) : "")
                + " kcal, fehérje " + protein + (judged ? "/" + ToolText.num(day.getTargets().getP()) : "")
                + " g, " + day.getMeals().size() + " étkezés" + (judged ? "" : FuelModeText.UNJUDGED_TAG) + "\n";
    }

    private String medicationCycle(UUID userId, LocalDate date) {
        return medicationRepository.findFirstByCreatedByAndActiveTrueAndDeletedFalse(userId).map(medication -> {
            MedicationCycle cycle = medicationCycleService.derive(userId, medication, date);
            return cycle.cycleDay() == 0 ? "" // active, but no dose to count from
                : "Gyógyszerciklus: " + medication.getName() + ", " + cycle.cycleDay() + ". ciklusnap ("
                    + cycle.phaseLabel() + ")\n";
        }).orElse("");
    }
}
