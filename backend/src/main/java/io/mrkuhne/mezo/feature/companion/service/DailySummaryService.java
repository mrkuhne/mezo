package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.service.synthesis.SynthesisDigest;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.appnotification.domain.AppNotificationKind;
import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationEmitter;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInText;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.medication.entity.MedicationDoseEntity;
import io.mrkuhne.mezo.feature.medication.entity.MedicationEntity;
import io.mrkuhne.mezo.feature.medication.repository.MedicationDoseRepository;
import io.mrkuhne.mezo.feature.medication.repository.MedicationRepository;
import io.mrkuhne.mezo.feature.medication.service.MedicationCycleService;
import io.mrkuhne.mezo.feature.medication.service.dto.MedicationCycle;
import io.mrkuhne.mezo.feature.intention.repository.DailyIntentionRepository;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.api.dto.MealResponse;
import io.mrkuhne.mezo.feature.companion.tools.FuelModeText;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.train.service.LoggedMovements;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * V2.2 narrative memory generator: composes a deterministic, date-scoped Hungarian digest of one
 * FINISHED day's L0 data (the V0.3 snapshot precedent, but past-tense and for a single past day),
 * then one cheap-tier {@link CompanionLlm} call turns it into a short narrative persisted as
 * {@code daily_summary}. Digest = pure code, narrative = pure LLM (NFR-M-4: never both in one
 * step). A day with zero L0 rows produces NO summary (nothing to remember); an existing summary
 * is returned untouched (idempotent — the LLM is not called again).
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class DailySummaryService {

    /** The form of the change stamp behind {@link #inputDigest}; raise it with every change of its wording. */
    static final String DIGEST_FORM = "2:";

    /** Prompt prefix the fake LLM dispatches on (the EXTRACTION_MARKER precedent). */
    public static final String SUMMARY_MARKER = "NAPI-ÖSSZEFOGLALÓ-FELADAT";

    // mezo-a64t: figures the model QUOTES BACK to the user go through ToolText.huWeight/huRate/
    // huHours — the precision is bound to the QUANTITY by name, so this renderer and every other
    // one hand the model the same number the same way. ToolText.num stays for payloads it PARSES.

    private static final String NARRATIVE_PROMPT = SUMMARY_MARKER + "\n"
            + "Írj rövid (3-5 mondatos), múlt idejű, magyar összefoglalót {{NÉV}} napjáról az alábbi "
            + "tényadatokból. Csak a megadott adatokra támaszkodj, semmit ne találj ki; a számokat "
            + "őrizd meg pontosan. Egyes szám harmadik személy helyett közvetlen, társ-hangú "
            + "fogalmazás (\"kemény leg-day volt\", nem \"a felhasználó edzett\").";

    private final DailySummaryRepository dailySummaryRepository;
    private final CompanionLlm companionLlm;
    private final CompanionProperties properties;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final ExerciseSetRepository exerciseSetRepository;
    private final SportSessionRepository sportSessionRepository;
    private final RunSessionLogRepository runSessionLogRepository;
    private final FuelDayService fuelDayService;
    private final SleepLogRepository sleepLogRepository;
    private final WeightLogRepository weightLogRepository;
    private final CheckInRepository checkInRepository;
    private final MedicationRepository medicationRepository;
    private final MedicationDoseRepository medicationDoseRepository;
    private final MedicationCycleService medicationCycleService;
    private final MentionRepository mentionRepository;
    private final DailyIntentionRepository dailyIntentionRepository;
    private final LlmCallContextHolder llmCallContextHolder;
    private final AppNotificationEmitter appNotificationEmitter;
    private final PromptPersona promptPersona;
    private final LearningPauseService learningPause;
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;

    /**
     * Atlas 3.2 ({@code background-synthesis}): the digest of what was LOGGED for the day, or null for a day with
     * nothing logged. The nightly refresh compares it with the one stored on the summary: a difference is late data
     * (something logged, edited or removed for that day after its summary was written). It hashes the day's own
     * records only — not the model's whole input: the nutrition target and the medication's name and phase are
     * computed "as of now" for a past day, so a new weigh-in or a changed goal would otherwise make every day of the
     * window look changed, night after night. Line order does not matter (ties between same-day rows may flip).
     *
     * <p>It starts with the {@link #DIGEST_FORM} it was built in (mezo-r36n9.585): when the stamp's own wording changes,
     * raise the form, and the older digests are taken stock of again instead of looking like late data.
     */
    @Transactional(readOnly = true)
    public String inputDigest(UUID userId, LocalDate date) {
        String logged = digest(userId, date, true);
        return logged == null ? null : DIGEST_FORM + SynthesisDigest.of(logged).substring(DIGEST_FORM.length());
    }

    /** A stored digest that can be compared with today's: same form of the stamp. */
    public static boolean isCurrentForm(String digest) {
        return digest != null && digest.startsWith(DIGEST_FORM);
    }

    /**
     * Generates (or returns the existing) summary for one finished day. Returns null for an
     * empty day. The caller (nightly job) pairs a non-null result with the embed writer —
     * returning the EXISTING row lets a failed embedding self-heal on the next run.
     */
    @Transactional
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
        String digest = digest(userId, date, false);
        if (digest == null) {
            log.debug("No L0 data for {} on {} — no summary", userId, date);
            return null;
        }
        String narrative = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.DAILY_SUMMARY),
                () -> companionLlm.complete(promptPersona.render(userId, NARRATIVE_PROMPT), digest));
        if (atlas.backgroundSynthesis() && (narrative == null || narrative.isBlank())) {
            // Atlas 3.2 residual (mezo-r36n9.485.31): a blank answer is not a summary — storing it with a matching
            // digest would mark the day "up to date" for good. Nothing is saved, so the next night asks again.
            log.warn("Blank daily-summary answer for {} on {} — nothing stored, the next night retries", userId, date);
            return null;
        }
        DailySummaryEntity summary = new DailySummaryEntity();
        summary.setCreatedBy(userId);
        summary.setSummaryDate(date);
        summary.setNarrative(narrative);
        if (atlas.backgroundSynthesis()) {
            // Atlas 3.2: what this narrative was written from, stored with it (same transaction)
            summary.setInputDigest(inputDigest(userId, date));
        }
        DailySummaryEntity saved = dailySummaryRepository.saveAndFlush(summary);
        appNotificationEmitter.emit(userId, AppNotificationKind.MEMORY_NOTE,
                "Napi összefoglaló kész",
                "A(z) " + date + " nap emléke megírva és beágyazva a memóriába.",
                AppNotificationKind.MEMORY_NOTE.deeplink(), saved.getId(),
                "memory_note:" + date);
        return saved;
    }

    /** Deterministic date-scoped digest — one labelled Hungarian line per present L0 block. */
    private String digest(UUID userId, LocalDate date, boolean loggedOnly) {
        List<String> blocks = new ArrayList<>();
        addTrain(blocks, userId, date, loggedOnly);
        addFuel(blocks, userId, date, loggedOnly);
        addSleep(blocks, userId, date);
        addWeight(blocks, userId, date);
        addMedication(blocks, userId, date, loggedOnly);
        addCheckIns(blocks, userId, date);
        addMentions(blocks, userId, date);
        addIntention(blocks, userId, date);
        if (blocks.isEmpty()) {
            return null;
        }
        if (loggedOnly) {
            java.util.Collections.sort(blocks); // a change stamp, not a prompt: order must not move it
        }
        return "Dátum: " + date + "\n" + String.join("\n", blocks);
    }

    private void addTrain(List<String> blocks, UUID userId, LocalDate date, boolean loggedOnly) {
        for (WorkoutSessionEntity w : workoutSessionRepository.findDoneInstancesBetween(userId, date, date)) {
            long sets = exerciseSetRepository
                    .findByCreatedByAndWorkoutSessionIdOrderByCreatedAtAsc(userId, w.getId()).stream()
                    .filter(s -> !s.isSkipped() && s.getReps() != null)
                    .count();
            blocks.add("Edzés: " + w.getDayLabel() + " (" + sets + " sorozat)");
        }
        sportSessionRepository.findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, date)
                .stream().filter(s -> date.equals(s.getDate()))
                // the shared written form (mezo-r36n9.581). mezo-b6zt sibling: the effort is out of ten; this digest is
                // PERSISTED as the day's narrative and later prompts read it back as history
                .forEach(s -> blocks.add("Sport: " + (loggedOnly ? sportStamp(s) : LoggedMovements.line(s))));
        runSessionLogRepository.findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, date)
                .stream().filter(r -> date.equals(r.getDate()))
                .forEach(r -> {
                    String notes = cap(proseOf(userId, "run_session_log", r.getId(), r.getCreatedAt(), r.getNotes()));
                    blocks.add("Futás: "
                            + (r.getCompletedRounds() != null ? r.getCompletedRounds() + " kör" : "megvolt")
                            + (r.getRpeActual() != null ? ", RPE " + r.getRpeActual() : "")
                            + (notes.isBlank() ? "" : " — \"" + notes + "\""));
                });
    }

    /** The change stamp's own form: everything he can edit on the session; an estimated kcal follows his weight, so no. */
    private static String sportStamp(SportSessionEntity s) {
        return s.getSport() + "|" + s.getTime() + "|" + s.getDurationMin() + "|" + s.getIntensity() + "|"
                + (s.getRpe() == null ? null : s.getRpe().stripTrailingZeros().toPlainString()) + "|"
                + (Boolean.FALSE.equals(s.getKcalIsEstimate()) ? s.getKcal() : null);
    }

    private void addFuel(List<String> blocks, UUID userId, LocalDate date, boolean loggedOnly) {
        FuelDayResponse day = fuelDayService.getDay(userId, date);
        if (day.getMeals().isEmpty()) {
            return;
        }
        String titles = day.getMeals().stream().map(MealResponse::getTitle)
                .collect(Collectors.joining(", "));
        if (loggedOnly) {
            // what was eaten; the target and the day's mode are today's reading of a past day
            blocks.add("Étkezés: " + ToolText.num(day.getConsumed().getKcal()) + " kcal, fehérje "
                    + ToolText.num(day.getConsumed().getP()) + " g, " + day.getMeals().size() + " étkezés ("
                    + titles + ")");
            return;
        }
        if (FuelModeText.isUnjudged(day)) {
            // Kihagyás S3: a kímélő day has no judged target — what was eaten, with the shared tag.
            blocks.add("Étkezés: " + ToolText.num(day.getConsumed().getKcal()) + " kcal, fehérje "
                    + ToolText.num(day.getConsumed().getP()) + " g, " + day.getMeals().size() + " étkezés ("
                    + titles + ")" + FuelModeText.UNJUDGED_TAG);
            return;
        }
        blocks.add("Étkezés: " + ToolText.num(day.getConsumed().getKcal()) + "/" + ToolText.num(day.getTargets().getKcal())
                + " kcal, fehérje " + ToolText.num(day.getConsumed().getP()) + "/" + ToolText.num(day.getTargets().getP())
                + " g, " + day.getMeals().size() + " étkezés (" + titles
                + ")");
    }

    private void addSleep(List<String> blocks, UUID userId, LocalDate date) {
        sleepLogRepository.findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, date)
                .stream().filter(s -> date.equals(s.getDate())).findFirst()
                .ifPresent(s -> {
                    String notes = cap(proseOf(userId, "sleep_log", s.getId(), s.getCreatedAt(), s.getNotes()));
                    // mezo-b6zt: the quality scale runs 1..10 (sleep.yml SleepLogRequest.quality) —
                    // this line hardcoded "/5", so an 8 was written into the day's memory as "8/5".
                    // The fragment is null when unrated, which keeps the old "omit entirely" branch.
                    String quality = ToolText.sleepQuality(s.getQuality());
                    // mezo-r36n9.573: the night ended this morning, so the day's dinner cannot have caused it
                    blocks.add("Előző éjszakai alvás: " + ToolText.huHours(s.getDurationH()) + " óra"
                            + (quality != null ? ", minőség " + quality : "")
                            + (s.getAwakenings() != null && s.getAwakenings() > 0
                                    ? ", " + s.getAwakenings() + " ébredés" : "")
                            + (notes.isBlank() ? "" : " — \"" + notes + "\""));
                });
    }

    private void addWeight(List<String> blocks, UUID userId, LocalDate date) {
        weightLogRepository.findFirstByCreatedByAndDeletedFalseAndDateOrderByCreatedAtDesc(userId, date)
                // mezo-a64t: the same body weight the context snapshot renders, so the same
                // formatter and the same precision — one number must not reach the model as
                // "83.694" here and "83,7" there.
                .ifPresent(w -> blocks.add(
                        "Súly: " + ToolText.huWeight(w.getWeightKg()) + " kg"));
    }

    private void addMedication(List<String> blocks, UUID userId, LocalDate date, boolean loggedOnly) {
        MedicationEntity med = medicationRepository
                .findFirstByCreatedByAndActiveTrueAndDeletedFalse(userId).orElse(null);
        if (med == null) {
            return;
        }
        MedicationCycle cycle = medicationCycleService.derive(userId, med, date);
        if (cycle.cycleDay() == 0) {
            return; // active med but no dose anchor — nothing day-specific to remember
        }
        MedicationDoseEntity lastOnOrBefore = medicationDoseRepository
                .findFirstByCreatedByAndMedicationIdAndDeletedFalseAndAdministeredDateLessThanEqualOrderByAdministeredDateDesc(
                        userId, med.getId(), date)
                .orElse(null);
        boolean dosedThatDay = lastOnOrBefore != null && date.equals(lastOnOrBefore.getAdministeredDate());
        if (loggedOnly) {
            // the cycle day follows from the logged doses; the name and the phase label are today's configuration
            blocks.add("Gyógyszer: " + cycle.cycleDay() + ". ciklusnap"
                    + (dosedThatDay ? ", dózis beadva: " + ToolText.num(lastOnOrBefore.getDose()) : ""));
            return;
        }
        blocks.add("Gyógyszer: " + med.getName() + " " + cycle.cycleDay() + ". ciklusnap ("
                + cycle.phaseLabel() + ")"
                + (dosedThatDay ? ", dózis beadva: " + ToolText.num(lastOnOrBefore.getDose()) + " " + med.getDoseUnit() : ""));
    }

    private void addCheckIns(List<String> blocks, UUID userId, LocalDate date) {
        for (CheckInEntity c : checkInRepository.findByCreatedByAndDateOrderBySlotTime(userId, date)) {
            String note = cap(proseOf(userId, "check_in", c.getId(), c.getCreatedAt(), c.getNote()));
            // mezo-b6zt sibling: this digest is PERSISTED as the day's narrative and read back as
            // history by later prompts, so a wrong figure outlives the message that produced it.
            // Check-in 2.0 (mezo-ck2): every answered item goes through the shared CheckInText —
            // the exact line ContextSnapshotAssembler renders for the same row; NULL = omitted.
            String values = CheckInText.render(c);
            blocks.add("Check-in" + (c.getSlotTime() != null ? " (" + c.getSlotTime() + ")" : "") + ":"
                    + (values.isEmpty() ? "" : " " + values)
                    + (note.isBlank() ? "" : " — \"" + note + "\""));
        }
    }

    /** People-említések tónussal + capelt kivonattal (V3.4 B1) — a nap legfrissebb 5 említése. */
    private void addMentions(List<String> blocks, UUID userId, LocalDate date) {
        ZoneId zone = ZoneId.systemDefault();
        mentionRepository.findAllByCreatedByAndDeletedFalseOrderByTsDesc(userId).stream()
                .filter(m -> date.equals(m.getTs().atZone(zone).toLocalDate()))
                .limit(5)
                .forEach(m -> blocks.add("Említés (" + m.getTone() + "): \"" + cap(m.getExcerpt()) + "\""));
    }

    /** Az esti intention-reflexió (V3.4 B1) — kategorikus válasz (yes|partial|no), magyarul. */
    private void addIntention(List<String> blocks, UUID userId, LocalDate date) {
        dailyIntentionRepository.findByCreatedByAndIntentionDateAndDeletedFalse(userId, date)
                .ifPresent(i -> blocks.add("Napi szándék-reflexió: " + switch (i.getReflection()) {
                    case "yes" -> "igen";
                    case "partial" -> "részben";
                    default -> "nem";
                }));
    }

    /** The record rule for a free-text field of a row of a NOT paused day: prose written (or edited) during a pause
     *  stays out of the digest, whatever day it is dated to. */
    private String proseOf(UUID userId, String table, UUID id, java.time.Instant createdAt, String text) {
        return learningPause.isPausedNote(userId, table, id, createdAt, null) ? null : text;
    }

    /** Minőségi mező capelése (V3.4 B1 — summary.note-max-chars); null/üres → üres string. */
    private String cap(String text) {
        if (text == null) {
            return "";
        }
        String trimmed = text.strip();
        int max = properties.summary().noteMaxChars();
        return trimmed.length() > max ? trimmed.substring(0, max) : trimmed;
    }
}
