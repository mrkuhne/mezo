package io.mrkuhne.mezo.feature.companion.tools;

import io.mrkuhne.mezo.feature.train.service.SportKindNames;
import io.mrkuhne.mezo.feature.train.service.LoggedMovements;
import io.mrkuhne.mezo.api.dto.ExerciseRecordResponse;
import io.mrkuhne.mezo.api.dto.MesoDay;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.RecordSetRef;
import io.mrkuhne.mezo.api.dto.RunPrescribedSession;
import io.mrkuhne.mezo.api.dto.RunningBlockResponse;
import io.mrkuhne.mezo.api.dto.SportScheduleSlotResponse;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.RunSessionLogEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseFeedbackRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.ExerciseRecordService;
import io.mrkuhne.mezo.feature.train.service.RunningService;
import io.mrkuhne.mezo.feature.train.service.SportService;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import io.mrkuhne.mezo.feature.train.service.SportSlotSkipService;
import io.mrkuhne.mezo.feature.train.service.TrainService;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.MesoWeeks;
import io.mrkuhne.mezo.feature.train.service.WeekVariant;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;

/** V0.5 read tools over the train feature (gym instances + sport/run history + forward plan). */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class TrainTools {

    /** get_training_plan's supported scope values; anything else (incl. null) falls back to "today". */
    private static final List<String> PLAN_SCOPES = List.of("today", "tomorrow", "week", "meso", "date");

    /** get_training_log's supported scope values; anything else (incl. null) falls back to "gym". */
    private static final List<String> LOG_SCOPES = List.of("gym", "latest", "sport", "run");

    /** The sport id of a run logged from the phone (SportService's twelve ids). */
    public static final String SPORT_RUNNING = "running";

    private final WorkoutSessionRepository workoutSessionRepository;
    private final ExerciseSetRepository exerciseSetRepository;
    private final SportSessionRepository sportSessionRepository;
    private final RunSessionLogRepository runSessionLogRepository;
    private final CompanionProperties properties;
    /** Review 2026-12-27, A3: the free-text notes follow the sensitivity gate, like the same notes in the recall. */
    private final io.mrkuhne.mezo.feature.companion.service.SensitivityGate gate;
    // Forward-plan collaborators (mezo-xixu): the planned day through EffectivePlanService (read-only —
    // NEVER WorkoutService.getToday, which auto-closes stale instances + ensures closing exercises,
    // the ContextSnapshotAssembler.todayLine precedent), TrainService.listMesocycles for scope=meso,
    // RunningService.listBlocks for the active block's prescribed runs.
    private final ExerciseRepository exerciseRepository;
    private final ExerciseFeedbackRepository exerciseFeedbackRepository;
    private final TrainService trainService;
    private final RunningService runningService;
    // mezo-ajp: the recurring weekly sport schedule is the ONLY forward-planned sport in the model
    // (sport_session is a backward log), so a day's sport can only come from here — read-only.
    private final SportService sportService;
    // mezo-d58h.5: the ONE skip predicate (SportSlotSkipService) — sportSlotsOn below MUST filter
    // through it, exactly like ContextSnapshotAssembler#dayLine, or the two read paths drift and
    // the AI contradicts the "skip tonight" card the user just tapped.
    private final SportSlotSkipService sportSlotSkipService;
    // Kihagyás S1 (mezo-q4xt2.1, review I2): the central RUN skip read — dayContentLine drops a
    // skipped prescribed run exactly like ContextSnapshotAssembler#dayLine does.
    private final PlannedSkipService plannedSkipService;
    // Read-only compute-on-read aggregation over working sets (ExerciseRecordService#list) —
    // NEVER a write-transactional method; there is none on this service.
    private final ExerciseRecordService exerciseRecordService;
    // dayContentLine's effective planned session: the per-date lighten overlay (mezo-d58h.5 — the AI must not
    // contradict the "lighten tomorrow" card) and, since Boop B7 K3 (mezo-r36n9.17), the ledger's move + lighten.
    private final EffectivePlanService effectivePlan;
    private final io.mrkuhne.mezo.feature.train.service.ExerciseCatalogLookup exerciseCatalog;

    @Tool(name = "get_training_log", description = "Múltbeli edzésnapló megadott ablakra scope szerint: "
            + "scope=latest — a legutóbbi sorozatokkal rögzített gym-edzés, az újabb üres lezárások jelzésével; "
            + "scope=gym — gym-edzések (legújabb elöl: dátum, edzésnap, munka/bemelegítő sorozatszám, össz- és munkavolumen, gyakorlatonként súly/ismétlés/RIR/jegyzet és visszajelzés); scope=sport — "
            + "sportalkalmak (röplabda, futás, bicikli, túra és minden más sport: időtartam, intenzitás, RPE, szettek); scope=run — MINDEN futás, "
            + "a futóprogramé és a sportként rögzített is (időtartam, RPE; programnál hét, session, kör). Edzések összeszámolásához: gym + sport + run, "
            + "de a sportként rögzített futás a sport és a run listában ugyanaz az alkalom. Használd, amikor a user MÚLTBELI edzésekről/sportról/"
            + "futásról kérdez. A legutóbbi gym-edzéshez scope=latest. scope: gym (alapértelmezés), latest, sport, run. A korábbi napok és teljes "
            + "adatok: read_personal_records(source=workout_session|exercise_set|exercise_feedback|sport_session|run_session_log).")
    public String getTrainingLog(
            @ToolParam(required = false, description = "gym|latest|sport|run (alapértelmezés: gym).") String scope,
            @ToolParam(required = false, description = "Hány napra visszamenőleg (latest: a beállított maximális ablak; egyébként 7 nap).") Integer days,
            ToolContext toolContext) {
        String s = normalizeLogScope(scope);
        return switch (s) {
            case "sport" -> renderSportLog(toolContext, days);
            case "run" -> renderRunLog(toolContext, days);
            case "latest" -> renderGymLog(toolContext, days, true);
            default -> renderGymLog(toolContext, days, false);
        };
    }

    private static String normalizeLogScope(String scope) {
        if (scope == null) {
            return "gym";
        }
        String s = scope.trim().toLowerCase();
        return LOG_SCOPES.contains(s) ? s : "gym";
    }

    /** scope=gym: done gym instances in the window, with per-instance set count + volume. */
    private String renderGymLog(ToolContext toolContext, Integer days, boolean latest) {
        UUID userId = ToolContexts.userId(toolContext);
        int d = ToolText.clamp(days, 1, properties.tools().maxWindowDays(), latest ? properties.tools().maxWindowDays() : 7);
        LocalDate today = LocalDate.now();
        List<WorkoutSessionEntity> instances =
                workoutSessionRepository.findDoneInstancesBetween(userId, today.minusDays(d - 1L), today).stream()
                        .sorted(java.util.Comparator.comparing(WorkoutSessionEntity::getDate)
                                .thenComparing(w -> w.getStartedAt() == null ? w.getCreatedAt() : w.getStartedAt())
                                .thenComparing(WorkoutSessionEntity::getId).reversed()).toList();
        String header = (latest ? "Legutóbbi rögzített gym-edzés" : "Gym-edzések") + " (utolsó " + d + " nap):";
        if (instances.isEmpty()) {
            return header + " " + ToolText.NO_DATA;
        }
        OpenAreas areas = gate.forMeasurements(toolContext);
        StringBuilder b = new StringBuilder(header);
        Map<UUID, String> exerciseNames = exerciseRepository.findIdentityRowsIncludingDeleted(userId).stream()
                .collect(Collectors.toMap(ExerciseRepository.ExerciseIdentityRow::getId,
                        ExerciseRepository.ExerciseIdentityRow::getName));
        for (WorkoutSessionEntity w : instances) {
            List<ExerciseSetEntity> allSets = exerciseSetRepository
                    .findByCreatedByAndWorkoutSessionIdOrderByCreatedAtAsc(userId, w.getId());
            List<ExerciseSetEntity> sets = allSets.stream()
                    .filter(s -> !s.isSkipped() && s.getReps() != null).toList();
            if (latest && sets.isEmpty()) {
                b.append("\nÜres lezárt alkalom: ").append(w.getDate()).append("; id=").append(w.getId())
                        .append(" — nincs végrehajtott, ismétléssel rögzített sorozat");
                ToolContexts.audit(toolContext).addRef("Workout", w.getDate().toString());
                continue;
            }
            BigDecimal volume = sets.stream()
                    .filter(s -> s.getWeightKg() != null)
                    .map(s -> s.getWeightKg().multiply(BigDecimal.valueOf(s.getReps())))
                    .reduce(BigDecimal.ZERO, BigDecimal::add);
            b.append('\n').append(w.getDate()).append(": ").append(w.getDayLabel());
            if (w.getType() != null) {
                b.append(" (").append(w.getType()).append(')');
            }
            long working = sets.stream().filter(s -> "working".equals(s.getKind())).count();
            long warmup = sets.stream().filter(s -> "warmup".equals(s.getKind())).count();
            BigDecimal workingVolume = sets.stream()
                    .filter(s -> "working".equals(s.getKind()) && s.getWeightKg() != null)
                    .map(s -> s.getWeightKg().multiply(BigDecimal.valueOf(s.getReps())))
                    .reduce(BigDecimal.ZERO, BigDecimal::add);
            b.append(" — ").append(sets.size()).append(" sorozat (").append(working)
                    .append(" munkasorozat, ").append(warmup).append(" bemelegítő), volumen ")
                    .append(ToolText.num(volume)).append(" kg; munkasorozatok volumene ")
                    .append(ToolText.num(workingVolume)).append(" kg");
            b.append("; id=").append(w.getId());
            if (w.getActiveSeconds() != null) b.append("; aktív másodperc: ").append(w.getActiveSeconds());
            for (ExerciseSetEntity set : allSets) {
                b.append("\n  ").append(exerciseNames.getOrDefault(set.getExerciseId(), set.getExerciseId().toString()))
                        .append(" #").append(set.getSetIndex()).append(" [").append(set.getKind()).append("]: ")
                        .append(set.isSkipped() ? "kihagyva" : ToolText.num(set.getWeightKg()) + " kg × "
                                + (set.getReps() == null ? "?" : set.getReps()));
                if (set.getRir() != null) b.append(", RIR ").append(set.getRir());
                if (set.getSide() != null) b.append(", oldal ").append(set.getSide());
                if (set.getTargetWeightKg() != null) b.append(", célsúly ").append(ToolText.num(set.getTargetWeightKg()));
                if (set.getTargetReps() != null) b.append(", célismétlés ").append(set.getTargetReps());
                if (set.getNote() != null && !set.getNote().isBlank()) {
                    b.append("; megjegyzés: ").append(SensitivityGate.note(areas, set.getNote()));
                }
            }
            for (var feedback : exerciseFeedbackRepository.findByCreatedByAndWorkoutSessionId(userId, w.getId())) {
                b.append("\n  visszajelzés: ")
                        .append(exerciseNames.getOrDefault(feedback.getExerciseId(), feedback.getExerciseId().toString()))
                        .append("; pump ").append(feedback.getPump()).append("/4; ízületi fájdalom ")
                        .append(feedback.getJointPain()).append("/3; terhelés ").append(feedback.getWorkload()).append("/3");
            }
            // The closing note in FULL here (mezo-d20.13). The context snapshot carries a clipped
            // copy on every turn; this tool is the just-in-time layer the "hogy ment kedden?"
            // question lands on, so it is the one place the whole sentence belongs. Blank renders
            // nothing — never a placeholder for what the user chose not to write (ADR 0010).
            String note = w.getClosingNote();
            if (note != null && !note.isBlank()) {
                b.append("\n  jegyzet: \"").append(SensitivityGate.note(areas, note.strip())).append('"');
            }
            if (latest) {
                ToolContexts.audit(toolContext).addRef("Workout", w.getDate().toString());
                return b.toString();
            }
        }
        if (latest) b.append("\nEbben az időablakban nincs sorozatokkal rögzített edzés; régebbi alkalmak: read_personal_records(source=workout_session)");
        if (!latest) instances.stream().limit(5).forEach(w ->
                ToolContexts.audit(toolContext).addRef("Workout", w.getDate().toString()));
        return b.toString();
    }

    /** scope=sport: sport sessions (röplabda/cross/TRX) in the window. */
    private String renderSportLog(ToolContext toolContext, Integer days) {
        UUID userId = ToolContexts.userId(toolContext);
        int d = ToolText.clamp(days, 1, properties.tools().maxWindowDays(), 7);
        LocalDate from = LocalDate.now().minusDays(d - 1L);
        List<SportSessionEntity> sport = sportSessionRepository
                .findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, from);
        String header = "Sportalkalmak (utolsó " + d + " nap):";
        if (sport.isEmpty()) {
            return header + " " + ToolText.NO_DATA;
        }
        OpenAreas areas = gate.forMeasurements(toolContext);
        StringBuilder b = new StringBuilder(header);
        for (SportSessionEntity s : sport) {
            b.append('\n').append(s.getDate()).append(": ").append(SportKindNames.of(s.getSport()));
            if (s.getDurationMin() != null) {
                b.append(' ').append(s.getDurationMin()).append(" perc");
            }
            String effort = LoggedMovements.effort(s); // the figure the pushed context shows, not a second one beside it
            if (effort != null) {
                b.append(", ").append(effort);
            }
            if (s.getSetsPlayed() != null) {
                b.append(", ").append(s.getSetsPlayed()).append(" szett");
            }
            if (s.getTime() != null) b.append("; idő: ").append(s.getTime());
            if (s.getShoulderStrain() != null) b.append("; vállterhelés ").append(s.getShoulderStrain()).append("/10");
            if (s.getJumpCount() != null) b.append("; ugrások ").append(s.getJumpCount());
            if (s.getRounds() != null) b.append("; körök ").append(s.getRounds());
            if (s.getNotes() != null) b.append("; jegyzet: ").append(SensitivityGate.note(areas, s.getNotes()));
            if (s.getKcal() != null) b.append("; energia ").append(s.getKcal()).append(" kcal, becslés: ").append(s.getKcalIsEstimate());
        }
        if (sport.stream().anyMatch(s -> SPORT_RUNNING.equals(s.getSport()))) {
            b.append("\nA futás a scope=run listában is szerepel — ugyanaz az alkalom, ne számold kétszer.");
        }
        sport.stream().limit(3).forEach(s ->
                ToolContexts.audit(toolContext).addRef("Sport", s.getDate().toString()));
        return b.toString();
    }

    /**
     * scope=run: every run in the window — the running block's log AND the runs logged on the phone, which are sport
     * sessions (mezo-r36n9.493: the chat answered "no run in the log" to someone who runs three times a week).
     */
    private String renderRunLog(ToolContext toolContext, Integer days) {
        UUID userId = ToolContexts.userId(toolContext);
        int d = ToolText.clamp(days, 1, properties.tools().maxWindowDays(), 7);
        LocalDate from = LocalDate.now().minusDays(d - 1L);
        List<RunSessionLogEntity> runs = runSessionLogRepository
                .findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, from);
        List<SportSessionEntity> sportRuns = sportSessionRepository
                .findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, from).stream()
                .filter(s -> SPORT_RUNNING.equals(s.getSport())).toList();
        String header = "Futások (utolsó " + d + " nap):";
        if (runs.isEmpty() && sportRuns.isEmpty()) {
            return header + " " + ToolText.NO_DATA;
        }
        // newest first across both logs, or "when did I last run?" reads the wrong line
        OpenAreas areas = gate.forMeasurements(toolContext);
        List<RunLine> lines = java.util.stream.Stream.concat(sportRuns.stream().map(s -> runLine(s, areas)),
                        runs.stream().map(r -> runLine(r, areas)))
                .sorted(java.util.Comparator.comparing(RunLine::date).reversed()).toList();
        StringBuilder b = new StringBuilder(header).append(' ').append(lines.size()).append(" alkalom");
        lines.forEach(l -> b.append('\n').append(l.date()).append(": ").append(l.text()));
        lines.stream().limit(3).forEach(l ->
                ToolContexts.audit(toolContext).addRef(l.refKind(), l.date().toString()));
        return b.toString();
    }

    /** One run of either log, ready to print. */
    private record RunLine(LocalDate date, String refKind, String text) { }

    private static RunLine runLine(SportSessionEntity s, OpenAreas areas) {
        StringBuilder b = new StringBuilder("futás");
        if (s.getDurationMin() != null) b.append(' ').append(s.getDurationMin()).append(" perc");
        if (s.getRpe() != null) b.append(", RPE ").append(ToolText.num(s.getRpe()));
        if (s.getTime() != null) b.append("; idő: ").append(s.getTime());
        if (s.getNotes() != null) b.append("; jegyzet: ").append(SensitivityGate.note(areas, s.getNotes()));
        if (s.getKcal() != null) b.append("; energia ").append(s.getKcal()).append(" kcal, becslés: ").append(s.getKcalIsEstimate());
        return new RunLine(s.getDate(), "Sport", b.toString());
    }

    private static RunLine runLine(RunSessionLogEntity r, OpenAreas areas) {
        StringBuilder b = new StringBuilder().append(r.getWeekNumber()).append(". hét ").append(r.getSessionKey());
        if (r.getCompletedRounds() != null) b.append(" — ").append(r.getCompletedRounds()).append(" kör");
        if (r.getRpeActual() != null) b.append(", RPE ").append(r.getRpeActual());
        if (r.getDurationMin() != null) b.append(", ").append(r.getDurationMin()).append(" perc");
        if (r.getHrRecoverySec() != null) b.append("; pulzusvisszaállás ").append(r.getHrRecoverySec()).append(" mp");
        if (r.getSprintLandmark() != null) b.append("; sprintpont: ").append(r.getSprintLandmark());
        if (r.getNotes() != null) b.append("; jegyzet: ").append(SensitivityGate.note(areas, r.getNotes()));
        if (r.getKcal() != null) b.append("; energia ").append(r.getKcal()).append(" kcal, becslés: ").append(r.getKcalIsEstimate());
        return new RunLine(r.getDate(), "Run", b.toString());
    }

    @Tool(name = "get_training_plan", description = "Az ELŐRE ütemezett edzésterv adott ablakra: gym-nap + "
            + "gyakorlatok, sport, futás; scope=meso a teljes aktív ciklus. Használd, amikor a user a "
            + "MAI/HOLNAPI/heti/jövőbeli edzésről vagy a mezociklus tervéről kérdez. scope: today "
            + "(alapértelmezés), tomorrow, week, meso, date."
            + " Teljes részletek, további mezők és előzmények: read_personal_records(source=mesocycle|workout_session|exercise|running_block|sport_schedule_slot, id/from/to/parentId/offset/contentOffset).")
    public String getTrainingPlan(
            @ToolParam(required = false, description = "today|tomorrow|week|meso|date (alapértelmezés: today).")
            String scope,
            @ToolParam(required = false, description = "ISO dátum (ÉÉÉÉ-HH-NN) — csak scope=date esetén.")
            String date,
            ToolContext toolContext) {
        UUID userId = ToolContexts.userId(toolContext);
        String s = normalizeScope(scope);
        if ("meso".equals(s)) {
            return renderMeso(userId, toolContext);
        }
        if ("week".equals(s)) {
            return renderWeek(userId, toolContext);
        }
        return renderDay(userId, s, resolveDate(s, date), toolContext);
    }

    private static String normalizeScope(String scope) {
        if (scope == null) {
            return "today";
        }
        String s = scope.trim().toLowerCase();
        return PLAN_SCOPES.contains(s) ? s : "today";
    }

    private static LocalDate resolveDate(String scope, String date) {
        LocalDate today = LocalDate.now();
        return switch (scope) {
            case "tomorrow" -> today.plusDays(1);
            case "date" -> parseDate(date, today);
            default -> today;
        };
    }

    /** An unparsable/missing date param falls back to today rather than failing the whole call. */
    private static LocalDate parseDate(String date, LocalDate fallback) {
        if (date == null || date.isBlank()) {
            return fallback;
        }
        try {
            return LocalDate.parse(date.trim());
        } catch (DateTimeParseException e) {
            return fallback;
        }
    }

    /**
     * today/tomorrow/date renders: the resolved gym day (via {@link EffectivePlanService#plannedSession}
     * — read-only, never {@code WorkoutService.getToday}) + the active running block's prescribed session for
     * that weekday. "nincs adat" only when there is NEITHER an active mesocycle NOR an active running block at
     * all — a real rest day within an active plan renders "pihenőnap", never fabricated as "no data".
     */
    private String renderDay(UUID userId, String scope, LocalDate date, ToolContext toolContext) {
        boolean hasActiveMeso = hasActiveMeso(userId);
        List<RunningBlockResponse> activeBlocks = activeRunningBlocks(userId);
        List<SportScheduleSlotResponse> sportSlots = sportService.getSchedule(userId);
        String header = "Edzésterv (" + dayHeaderLabel(scope, date) + "):";
        // mezo-ajp: a scheduled sport slot is a plan in its own right — a volleyball evening with
        // no meso and no running block must never render "nincs adat".
        if (!hasActiveMeso && activeBlocks.isEmpty() && sportSlots.isEmpty()) {
            return header + " " + ToolText.NO_DATA;
        }
        ToolContexts.audit(toolContext).addRef("TrainingPlan", date.toString());
        return header + "\n" + dayContentLine(userId, date, activeBlocks, sportSlots);
    }

    /** The next 7 days (today..+6), one compact line per day — same content as {@link #renderDay}. */
    private String renderWeek(UUID userId, ToolContext toolContext) {
        LocalDate today = LocalDate.now();
        boolean hasActiveMeso = hasActiveMeso(userId);
        List<RunningBlockResponse> activeBlocks = activeRunningBlocks(userId);
        List<SportScheduleSlotResponse> sportSlots = sportService.getSchedule(userId);
        String header = "Edzésterv (" + today + " – " + today.plusDays(6) + "):";
        if (!hasActiveMeso && activeBlocks.isEmpty() && sportSlots.isEmpty()) {
            return header + " " + ToolText.NO_DATA;
        }
        StringBuilder b = new StringBuilder(header);
        for (int i = 0; i < 7; i++) {
            LocalDate d = today.plusDays(i);
            b.append('\n').append(d).append(": ").append(dayContentLine(userId, d, activeBlocks, sportSlots));
        }
        ToolContexts.audit(toolContext).addRef("TrainingPlan", today + ".." + today.plusDays(6));
        return b.toString();
    }

    /**
     * "gym ({day-label}): {exercises}" (or "pihenőnap (gym)"), then an optional "; sport: …" per
     * schedule slot falling on this date's weekday, then an optional "; futás: {label}" tail —
     * the same three parts, in the same order, as {@code ContextSnapshotAssembler}'s Ma:/Holnap:.
     */
    private String dayContentLine(UUID userId, LocalDate date, List<RunningBlockResponse> activeBlocks,
            List<SportScheduleSlotResponse> sportSlots) {
        // The effective plan (Boop B7 K3, mezo-r36n9.17) — the SAME helper ContextSnapshotAssembler.dayLine reads, so the
        // tool and the chat snapshot cannot drift: a moved session on its new day under that day's label, the per-date
        // lighten overlay (mezo-d58h.5) and then the ledger's accepted lighten.
        // mezo-4qu: the gym half is rendered by the SHARED ToolText.gymLine, exactly like the sport
        // half (ToolText.sportLine) — the tool and the chat snapshot can no longer disagree about a
        // day. An absent session yields no exercises, which the helper reads as a rest day.
        Optional<EffectivePlanService.PlannedSession> planned = effectivePlan.plannedSession(userId, date);
        StringBuilder line = new StringBuilder(ToolText.gymLine(
                planned.map(EffectivePlanService.PlannedSession::label).orElse(null),
                planned.map(p -> p.exercises().stream()
                        .map(e -> ToolText.exerciseLine(e.getName(), p.sets(e), e.getRepMin(), e.getRepMax()))
                        .toList()).orElse(List.of())));
        sportSlotsOn(userId, sportSlots, date).forEach(s -> line.append("; ").append(ToolText.sportLine(
                s.getSport(), s.getTime(), s.getKind() == null ? null : s.getKind().getValue(),
                s.getDurationMin())));
        activeBlocks.stream().findFirst()
                .flatMap(block -> runSession(block, date))
                .filter(sess -> !plannedSkipService.isRunSkipped(userId, date, sess.getKey()))
                .map(RunPrescribedSession::getLabel)
                .ifPresent(label -> line.append("; futás: ").append(label));
        return line.toString();
    }

    /**
     * The recurring slots whose weekday matches {@code date} (slot convention: 0=Hét..6=Vas), minus
     * any occurrence the user skipped for that exact date (mezo-d58h.5, SportSlotSkipService — the
     * ONE predicate; see {@link ContextSnapshotAssembler}'s {@code dayLine}, which must apply it the
     * same way or the two read paths disagree about the same day).
     */
    private List<SportScheduleSlotResponse> sportSlotsOn(UUID userId, List<SportScheduleSlotResponse> slots,
            LocalDate date) {
        int dow = date.getDayOfWeek().getValue() - 1;
        return slots.stream()
                .filter(s -> s.getDayOfWeek() != null && s.getDayOfWeek() == dow)
                .filter(s -> !sportSlotSkipService.isSkipped(userId, dow, s.getTime(), date))
                .toList();
    }

    /** scope=meso: the active mesocycle's full structure — weeks/phases/day-templates. */
    private String renderMeso(UUID userId, ToolContext toolContext) {
        MesocycleResponse active = trainService.listMesocycles(userId).stream()
                .filter(m -> m.getStatus() == MesocycleResponse.StatusEnum.ACTIVE
                        || m.getStatus() == MesocycleResponse.StatusEnum.PAUSED)
                .findFirst().orElse(null);
        if (active == null) {
            return "Mezociklus terv: " + ToolText.NO_DATA;
        }
        boolean alternates = active.getDays().stream().anyMatch(d -> d.getWeekVariant() != null);
        boolean paused = active.getStatus() == MesocycleResponse.StatusEnum.PAUSED;
        // The stored week moves only when he opens a workout; the two weeks change every Monday (mezo-r36n9.593).
        int week = alternates && !paused && active.getStartDate() != null
                ? MesoWeeks.clampWeek(active.getStartDate(), active.getWeeks()) : active.getCurrentWeek();
        StringBuilder b = new StringBuilder("Mezociklus terv: ").append(active.getTitle())
                .append(" — ").append(week).append('/').append(active.getWeeks()).append(". hét");
        if (alternates) {
            b.append(", váltott hetek: ").append(paused ? "A és B felváltva"
                    : week >= active.getWeeks() ? "most a könnyű hét megy, az " + WeekVariant.A + " hét napjaival"
                    : "most " + (WeekVariant.B.equals(WeekVariant.ofWeek(week)) ? "a B" : "az A") + " hét megy");
        }
        if (paused) {
            // paused by him (mezo-r36n9.288.28): never suggest starting a new block — that would close this one
            b.append(" — SZÜNETEL ").append(active.getPausedOn()).append(" óta (a ")
                .append(active.getPausedWeek()).append(". hétnél állt meg; folytatni a Mezociklus oldalon lehet)");
        }
        if (active.getSplit() != null) {
            b.append(" (").append(active.getSplit()).append(')');
        }
        if (!active.getPhaseCurve().isEmpty()) {
            b.append("; fázisok: ").append(active.getPhaseCurve().stream()
                    .map(MesocycleResponse.PhaseCurveEnum::getValue).collect(Collectors.joining(", ")));
        }
        for (MesoDay day : active.getDays()) {
            b.append('\n').append(day.getWeekVariant() == null ? "" : day.getWeekVariant() + " hét, ")
                    .append(day.getDay()).append(": ").append(day.getType());
            if (!day.getExercises().isEmpty()) {
                b.append(" — ").append(day.getExercises().stream()
                        .map(e -> ToolText.exerciseLine(e.getName(), e.getWorkingSets(), e.getRepMin(), e.getRepMax()))
                        .collect(Collectors.joining(", ")));
            }
        }
        ToolContexts.audit(toolContext).addRef("TrainingPlan", active.getTitle());
        return b.toString();
    }

    private boolean hasActiveMeso(UUID userId) {
        return trainService.listMesocycles(userId).stream()
                .anyMatch(m -> m.getStatus() == MesocycleResponse.StatusEnum.ACTIVE
                        || m.getStatus() == MesocycleResponse.StatusEnum.PAUSED);
    }

    private List<RunningBlockResponse> activeRunningBlocks(UUID userId) {
        return runningService.listBlocks(userId).stream()
                .filter(b -> b.getStatus() == RunningBlockResponse.StatusEnum.ACTIVE)
                .toList();
    }

    private static String dayHeaderLabel(String scope, LocalDate date) {
        return switch (scope) {
            case "tomorrow" -> "holnap, " + date;
            case "date" -> date.toString();
            default -> "ma, " + date;
        };
    }

    /**
     * The active running block's prescribed session for {@code date}'s weekday — week derived from
     * the block's startDate (the {@code TrainService.clampWeek}/{@code ContextSnapshotAssembler
     * .tomorrowRunPart} idiom), not the stored currentWeek, so it resolves correctly for ANY date in
     * the block's span (renderWeek walks 7 distinct dates, not just "today").
     */
    private static Optional<RunPrescribedSession> runSession(RunningBlockResponse block, LocalDate date) {
        if (block.getStructure() == null || block.getStructure().getWeeks() == null
                || block.getWeeks() == null || block.getWeeks() <= 0 || block.getStartDate() == null) {
            return Optional.empty();
        }
        long week = Math.clamp(ChronoUnit.DAYS.between(block.getStartDate(), date) / 7 + 1, 1, block.getWeeks());
        int dow = date.getDayOfWeek().getValue() - 1;
        return block.getStructure().getWeeks().stream()
                .filter(w -> w.getWeekNumber() != null && w.getWeekNumber() == week)
                .findFirst()
                .flatMap(w -> w.getSessions().stream()
                        .filter(sess -> sess.getDayOfWeek() != null && sess.getDayOfWeek() == dow)
                        .findFirst());
    }

    @Tool(name = "get_exercise_catalog", description = "A gyakorlatkatalógus izomcsoportonként: a gyakorlatok pontos neve, "
            + "fajtája (összetett / izolációs) és eszköze. Egyedi edzés összeállításához ebből válassz, a nevet pontosan "
            + "így add tovább.")
    public String getExerciseCatalog(
            @ToolParam(required = false, description = "Izomcsoportok vesszővel: chest, shoulder, back, biceps, triceps, "
                    + "quad, ham, glute, calf, core, traps. Üresen mind.") String muscles,
            ToolContext toolContext) {
        java.util.List<String> wanted = muscles == null || muscles.isBlank() ? java.util.List.of()
            : java.util.Arrays.stream(muscles.toLowerCase(java.util.Locale.ROOT).split("[,\\s]+"))
                .filter(s -> !s.isBlank()).toList();
        StringBuilder out = new StringBuilder("Gyakorlatkatalógus (név · izom · fajta · eszköz):\n");
        String group = null;
        for (io.mrkuhne.mezo.feature.train.service.ExerciseCatalogLookup.Entry e : exerciseCatalog.all()) {
            String muscle = e.muscle() == null ? "" : e.muscle();
            if (!wanted.isEmpty() && wanted.stream().noneMatch(muscle::startsWith)) {
                continue;
            }
            if (!muscle.equals(group)) {
                out.append("[").append(muscle).append("]\n");
                group = muscle;
            }
            out.append("- ").append(e.name()).append(" · ")
                .append("compound".equals(e.type()) ? "összetett" : "plyo".equals(e.type()) ? "plyo" : "izolációs")
                .append(" · ").append(e.equipment()).append("\n");
        }
        return group == null ? "Gyakorlatkatalógus: " + ToolText.NO_DATA : out.toString();
    }

    @Tool(name = "get_exercise_records", description = "Egyéni csúcsok (PR) és becsült 1RM (e1RM, Epley) "
            + "gyakorlatonként: legjobb szett, rep-rekordok, utóbbi top-szettek. Használd, amikor a user "
            + "PR-ról, rekordról, 'meg tudom-e dönteni', vagy egy gyakorlat legjobbjairól kérdez."
            + " Teljes részletek, további mezők és előzmények: read_personal_records(source=exercise|exercise_set, id/from/to/parentId/offset/contentOffset).")
    public String getExerciseRecords(
            @ToolParam(required = false, description = "Gyakorlat neve (részleges egyezés is jó) — "
                    + "üresen a legjobb e1RM-ek toplistáját adja.") String exercise,
            ToolContext toolContext) {
        UUID userId = ToolContexts.userId(toolContext);
        List<ExerciseRecordResponse> records = exerciseRecordService.list(userId);
        if (records.isEmpty()) {
            return "Egyéni csúcsok (PR): " + ToolText.NO_DATA;
        }
        if (exercise == null || exercise.isBlank()) {
            return renderTopRecords(records, toolContext);
        }
        String needle = exercise.trim().toLowerCase();
        List<ExerciseRecordResponse> matches = records.stream()
                .filter(r -> r.getName() != null && r.getName().toLowerCase().contains(needle))
                .toList();
        if (matches.isEmpty()) {
            return "Egyéni csúcsok (PR) — \"" + exercise + "\": " + ToolText.NO_DATA;
        }
        return renderRecordDetails(matches, toolContext);
    }

    /** No-arg summary: the strongest lifts ranked by estimated 1RM (bodyweight-only exercises have none). */
    private String renderTopRecords(List<ExerciseRecordResponse> records, ToolContext toolContext) {
        List<ExerciseRecordResponse> top = records.stream()
                .filter(r -> r.getBestE1rm() != null)
                .sorted(Comparator.comparing((ExerciseRecordResponse r) -> r.getBestE1rm().getValue()).reversed())
                .toList();
        if (top.isEmpty()) {
            return "Egyéni csúcsok (PR): " + ToolText.NO_DATA;
        }
        StringBuilder b = new StringBuilder("Egyéni csúcsok (PR), legjobb becsült 1RM szerint:");
        for (ExerciseRecordResponse r : top) {
            b.append('\n').append(r.getName()).append(": e1RM ")
                    .append(ToolText.num(r.getBestE1rm().getValue())).append(" kg")
                    .append(" (legjobb szett: ").append(renderSetRef(r.getBestSet())).append(')');
            ToolContexts.audit(toolContext).addRef("ExerciseRecord", r.getName());
        }
        return b.toString();
    }

    /** With-name detail: full PR breakdown per matching exercise (bestSet/e1RM, rep records, recent top sets). */
    private String renderRecordDetails(List<ExerciseRecordResponse> matches, ToolContext toolContext) {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < matches.size(); i++) {
            ExerciseRecordResponse r = matches.get(i);
            if (i > 0) {
                b.append('\n');
            }
            b.append(r.getName()).append(" — PR:");
            if (r.getBestSet() == null && r.getBestE1rm() == null) {
                b.append(' ').append(ToolText.NO_DATA).append(" (testsúlyos gyakorlat, nincs súly-PR)");
            } else {
                if (r.getBestSet() != null) {
                    b.append("\nlegjobb szett: ").append(renderSetRef(r.getBestSet()));
                }
                if (r.getBestE1rm() != null) {
                    b.append("\ne1RM: ").append(ToolText.num(r.getBestE1rm().getValue())).append(" kg (")
                            .append(renderSetRef(r.getBestE1rm().getSet())).append(')');
                }
            }
            if (!r.getRepRecords().isEmpty()) {
                b.append("\nrekordok ismétlésenként: ").append(r.getRepRecords().stream()
                        .map(this::renderSetRef).collect(Collectors.joining(", ")));
            }
            if (!r.getRecentTopSets().isEmpty()) {
                b.append("\nutóbbi top szettek: ").append(r.getRecentTopSets().stream()
                        .map(this::renderSetRef).collect(Collectors.joining(", ")));
            }
            ToolContexts.audit(toolContext).addRef("ExerciseRecord", r.getName());
        }
        return b.toString();
    }

    /** "{weight} kg × {reps} ({date})", falling back to a rep-only line for bodyweight sets — never "null". */
    private String renderSetRef(RecordSetRef ref) {
        if (ref == null) {
            return ToolText.NO_DATA;
        }
        StringBuilder s = new StringBuilder();
        if (ref.getWeightKg() != null) {
            s.append(ToolText.num(ref.getWeightKg())).append(" kg × ").append(ref.getReps());
        } else {
            s.append(ref.getReps()).append(" ismétlés (testsúly)");
        }
        if (ref.getDate() != null) {
            s.append(" (").append(ref.getDate()).append(')');
        }
        return s.toString();
    }
}
