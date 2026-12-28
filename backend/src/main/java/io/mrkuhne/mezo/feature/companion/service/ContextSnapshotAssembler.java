package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.api.dto.GymScheduleSlotResponse;
import io.mrkuhne.mezo.api.dto.HabitSummaryResponse;
import io.mrkuhne.mezo.api.dto.IntentionDayResponse;
import io.mrkuhne.mezo.api.dto.IntentionFocusResponse;
import io.mrkuhne.mezo.api.dto.MacroSet;
import io.mrkuhne.mezo.api.dto.ProtocolResponse;
import io.mrkuhne.mezo.api.dto.RitualDayResponse;
import io.mrkuhne.mezo.api.dto.SportScheduleSlotResponse;
import io.mrkuhne.mezo.api.dto.WeightTrendResponse;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInText;
import io.mrkuhne.mezo.feature.biometrics.profile.entity.BiometricProfileEntity;
import io.mrkuhne.mezo.feature.biometrics.profile.repository.BiometricProfileRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepAnchorPort;
import io.mrkuhne.mezo.feature.companion.port.CapacityContextPort;
import io.mrkuhne.mezo.feature.companion.port.SeasonContextPort;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightTrendService;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.tools.FuelModeText;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.companion.tools.TrainTools;
import io.mrkuhne.mezo.feature.fuel.service.IntakeService;
import io.mrkuhne.mezo.feature.fuel.service.ProtocolService;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.goal.repository.GoalRepository;
import io.mrkuhne.mezo.feature.habit.service.HabitService;
import io.mrkuhne.mezo.feature.intention.service.IntentionService;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.medication.entity.MedicationEntity;
import io.mrkuhne.mezo.feature.medication.repository.MedicationRepository;
import io.mrkuhne.mezo.feature.medication.service.MedicationCycleService;
import io.mrkuhne.mezo.feature.medication.service.dto.MedicationCycle;
import io.mrkuhne.mezo.feature.ritual.service.RitualService;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.entity.RunningBlockEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import io.mrkuhne.mezo.feature.train.repository.RunningBlockRepository;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.GymScheduleService;
import io.mrkuhne.mezo.feature.train.service.LoggedMovements;
import io.mrkuhne.mezo.feature.train.service.SportKindNames;
import io.mrkuhne.mezo.feature.train.service.RecoveryPeriodService;
import io.mrkuhne.mezo.feature.train.service.RecoveryReturnPolicy;
import io.mrkuhne.mezo.feature.train.service.SportService;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import io.mrkuhne.mezo.feature.train.service.SportSlotSkipService;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.regex.Pattern;
import java.util.Comparator;
import java.util.Collections;
import java.time.temporal.TemporalAdjusters;
import java.time.DayOfWeek;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * V0.3 — the "pain-killer" (spec §4): renders today's cross-feature state as a compact,
 * deterministic Hungarian text block for the chat system prompt. Read-only composition of
 * EXISTING feature reads — companion depends on the other features, never the reverse.
 * Missing data renders as explicit "nincs adat", never invented; no LLM anywhere.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ContextSnapshotAssembler {

    static final String HEADER = "\n\nAKTUÁLIS ÁLLAPOT (pillanatkép — ";
    /** Delegated, not re-spelled (bd mezo-qp1x): the feed generators' fail-closed provenance
     *  filter decides whether to offer the model a source by looking for THIS literal in the
     *  rendered snapshot. Two copies of it means a silent total loss of provenance chips the day
     *  they diverge — and the filter drops candidates on no-match, so nothing would fail. */
    static final String NO_DATA = ToolText.NO_DATA;
    /** dayOfWeek 0=Hétfő..6=Vasárnap (GymScheduleSlotEntity convention). */
    private static final List<String> HU_DAYS = List.of("H", "K", "Sze", "Cs", "P", "Szo", "V");
    private static final DateTimeFormatter HH_MM = DateTimeFormatter.ofPattern("HH:mm");
    // mezo-a64t: display precision belongs to the QUANTITY, not to the call site — a body weight is
    // one decimal wherever it appears ([Profil] measurement, súlytrend, [Cél] start → target), a
    // weekly rate two, sleep hours one. That binding lives in ToolText.huWeight/huRate/huHours, so
    // the same quantity cannot render two ways here, in the tools, or in the day narrative.

    private final BiometricProfileRepository biometricProfileRepository;
    private final WeightTrendService weightTrendService;
    private final WeightLogRepository weightLogRepository;
    private final GoalRepository goalRepository;
    private final MesocycleRepository mesocycleRepository;
    private final GymScheduleService gymScheduleService;
    private final SportService sportService;
    // mezo-d58h.5: the ONE skip predicate (SportSlotSkipService) — dayLine below MUST filter through
    // it, exactly like TrainTools#sportSlotsOn, or the two read paths drift and the AI contradicts
    // the "skip tonight" card the user just tapped.
    private final SportSlotSkipService sportSlotSkipService;
    // Kihagyás S1 (mezo-q4xt2.1, review I2): the central RUN skip read — runPart drops a skipped
    // prescribed run, the same filter TrainTools#dayContentLine applies.
    private final PlannedSkipService plannedSkipService;
    /** The day's effective planned session: the per-date lighten overlay (mezo-d58h.5 — the AI must not contradict
     *  the "lighten tomorrow" card) and, since Boop B7 K3 (mezo-r36n9.17), the ledger's move + lighten. */
    private final EffectivePlanService effectivePlan;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final SportSessionRepository sportSessionRepository;
    private final RunSessionLogRepository runSessionLogRepository;
    private final RunningBlockRepository runningBlockRepository;
    // Kihagyás S2 (mezo-q4xt2.2, task 6): the read side of kímélő mód — trainBlock's tone line and
    // comeback-ramp line. Train, never the reverse (companion depends on train, not vice versa).
    private final RecoveryPeriodService recoveryPeriodService;
    private final FuelDayService fuelDayService;
    private final ProtocolService protocolService;
    private final IntakeService intakeService;
    private final MedicationRepository medicationRepository;
    private final MedicationCycleService medicationCycleService;
    private final SleepLogRepository sleepLogRepository;
    private final CheckInRepository checkInRepository;
    private final SleepAnchorPort sleepAnchorPort;
    private final ObjectProvider<HabitService> habitService;
    private final ObjectProvider<IntentionService> intentionService;
    private final ObjectProvider<RitualService> ritualService;
    private final PeopleSnapshotBlock peopleSnapshotBlock;
    private final SensitivityGate gate;
    private final LifeGoalSnapshotBlock lifeGoalSnapshotBlock;
    private final CompanionProperties properties;
    /** Boop B6 Évad S2 (mezo-r36n9.16): the season's rules, right after the goal block. */
    private final SeasonContextPort seasonContext;
    /** Boop B7 K2 (mezo-r36n9.17): today's capacity verdict, right after the season lines. */
    private final CapacityContextPort capacityContext;

    /**
     * The chat-turn variant — nine blocks, {@code [Emberek]} ({@link PeopleSnapshotBlock}) sitting
     * between {@code [Napi gyakorlat]} and {@code [Mai üzemanyag]}. Chat-only: see
     * {@link #renderWithoutBiometrics} for why the morning message never sees the circle.
     */
    public String render(UUID userId, LocalDate today) {
        return render(userId, today, gate.always());
    }

    /**
     * Atlas 4.2 (sensitivity-gate): {@code areas} decide about the circle — it is left out entirely where no question
     * opened anything (a message Atlas starts); all of it while the gate is off.
     */
    public String render(UUID userId, LocalDate today, OpenAreas areas) {
        return HEADER + today + "):\n"
                + profileBlock(userId, today, true) + '\n'
                + goalBlock(userId, today) + '\n'
                + seasonLines(userId, today)
                + capacityLines(userId, today)
                + lifeGoalLine(userId, today)
                + trainBlock(userId, today, SensitivityGate.measurements(areas)) + '\n'
                + practiceBlock(userId, today) + '\n'
                + (OpenAreas.NONE.equals(areas) ? "" : peopleLine(userId, today, areas))
                + fuelBlock(userId, today) + '\n'
                + medicationBlock(userId, today) + '\n'
                + recoveryBlock(userId, today, true, SensitivityGate.measurements(areas));
    }

    /**
     * mezo-x6oa: the [Emberek] block ({@link PeopleSnapshotBlock}) — CHAT variant only. The
     * morning message ({@link #renderWithoutBiometrics}) deliberately never sees the circle:
     * that would be the companion bringing people up unprompted. "" when configured off, so no
     * stray blank line is left behind.
     */
    private String peopleLine(UUID userId, LocalDate today, OpenAreas areas) {
        String block = peopleSnapshotBlock.render(userId, today, areas);
        return block.isEmpty() ? "" : block + '\n';
    }

    /** Boop B6 Évad S2: the [Évad] lines in BOTH variants (the season's rules shape every answer and the morning
     *  message alike); "" without an active season, so no stray blank line is left behind. */
    private String seasonLines(UUID userId, LocalDate today) {
        String block = seasonContext.render(userId, today);
        return block == null || block.isBlank() ? "" : block.strip() + '\n';
    }

    /** Boop B7 K2: the [Kapacitás] line in BOTH variants; "" without data. Stored-only read, never breaks the context. */
    private String capacityLines(UUID userId, LocalDate today) {
        try {
            String block = capacityContext.render(userId, today);
            return block == null || block.isBlank() ? "" : block.strip() + '\n';
        } catch (RuntimeException e) {
            return "";
        }
    }

    /** mezo-iizd.10: [Célok] MINDKÉT variánsban — user-döntés: a reggeli cél-emlékeztető kívánt,
     *  támogató nudge (eltérés az [Emberek] chat-only precedensétől). "" ha konfigurálva ki. */
    private String lifeGoalLine(UUID userId, LocalDate today) {
        String block = lifeGoalSnapshotBlock.render(userId, today);
        return block.isEmpty() ? "" : block + '\n';
    }

    /**
     * The morning-message variant (companion-feed, spec §3): eight blocks — the same composition
     * as {@link #render}'s nine minus the [Emberek] circle (mezo-x6oa: that would be the
     * companion bringing people up unprompted) — and it strips weight/sleep entirely at the
     * source. The morning message is generated BEFORE those get logged for the day, and a prompt
     * prohibition alone is not enough (the model would still see and could still leak the
     * numbers).
     */
    public String renderWithoutBiometrics(UUID userId, LocalDate today) {
        return HEADER + today + "):\n"
                + profileBlock(userId, today, false) + '\n'
                + goalBlock(userId, today) + '\n'
                + seasonLines(userId, today)
                + capacityLines(userId, today)
                + lifeGoalLine(userId, today)
                + trainBlock(userId, today, gate.proactive()) + '\n'
                + practiceBlock(userId, today) + '\n'
                + fuelBlock(userId, today) + '\n'
                + medicationBlock(userId, today) + '\n'
                + recoveryBlock(userId, today, false, gate.proactive());
    }

    /**
     * mezo-r36n9.477 (owner 2026-12-14: „pótold”) — the snapshot parts the Boop chat's „Ma” and „Elmúlt napok”
     * blocks do not carry, sent with every Boop turn: profile + weigh-in + weight trend, the goal, season, capacity,
     * life goals, the mesocycle with kímélő mód / comeback, the daily practice and the medication. Today's plan,
     * food, sleep and check-ins stay in {@code BoopDayContext} (no second, differently worded copy).
     */
    public String renderBoopBackground(UUID userId, LocalDate today) {
        StringBuilder meso = new StringBuilder();
        mesoLine(meso, userId, today);
        kimeloModLine(meso, userId, today);
        return "\n[Háttér — Boop látja] Hosszabb távú állapot; a mai nap és az előző napok a fenti blokkokban.\n"
                + profileBlock(userId, today, true) + '\n'
                + goalBlock(userId, today) + '\n'
                + seasonLines(userId, today)
                + capacityLines(userId, today)
                + lifeGoalLine(userId, today)
                + meso + '\n'
                + practiceBlock(userId, today) + '\n'
                + medicationBlock(userId, today) + '\n';
    }

    /**
     * The standing state for a text that plans the week after a closed one (mezo-r36n9.573): profile, goal, season,
     * mesocycle with kímélő mód / comeback, and medication; nothing of today's diary or plan.
     */
    public String renderStanding(UUID userId, LocalDate today) {
        StringBuilder meso = new StringBuilder();
        mesoLine(meso, userId, today);
        kimeloModLine(meso, userId, today);
        return profileBlock(userId, today, true) + '\n'
                + goalBlock(userId, today) + '\n'
                + seasonLines(userId, today)
                + meso + '\n'
                + medicationBlock(userId, today) + '\n';
    }

    /** The kímélő mód / comeback sentence on its own, "" when neither holds: no advice may miss it (mezo-r36n9.573). */
    public String renderRecovery(UUID userId, LocalDate today) {
        StringBuilder b = new StringBuilder();
        kimeloModLine(b, userId, today);
        return b.isEmpty() ? "" : "[Edzés] " + b.substring(2);
    }

    /** „[Edzés] mezociklus: X — 3/8. hét (split)” — shared by {@link #trainBlock} and the Boop background. */
    private void mesoLine(StringBuilder b, UUID userId, LocalDate today) {
        b.append("[Edzés] mezociklus: ");
        MesocycleEntity meso = mesocycleRepository.findByCreatedByAndStatusAndDeletedFalse(userId, "active")
                .stream().findFirst().orElse(null);
        if (meso == null) {
            b.append(NO_DATA);
            return;
        }
        b.append(meso.getTitle());
        if (meso.getStartDate() != null && meso.getWeeks() != null && meso.getWeeks() > 0) {
            // week derived from startDate (TrainService.clampWeek idiom) — the stored currentWeek can lag
            long week = Math.clamp(ChronoUnit.DAYS.between(meso.getStartDate(), today) / 7 + 1, 1, meso.getWeeks());
            b.append(" — ").append(week).append('/').append(meso.getWeeks()).append(". hét");
        }
        if (meso.getSplit() != null) {
            b.append(" (").append(meso.getSplit()).append(')');
        }
    }

    private String profileBlock(UUID userId, LocalDate today, boolean withWeight) {
        BiometricProfileEntity profile =
                biometricProfileRepository.findByCreatedByAndDeletedFalse(userId).orElse(null);
        StringBuilder b = new StringBuilder("[Profil] ");
        if (profile == null) {
            b.append(NO_DATA);
        } else {
            b.append(ToolText.num(profile.getHeightCm())).append(" cm");
            if (profile.getBirthDate() != null) {
                b.append(", ").append(ChronoUnit.YEARS.between(profile.getBirthDate(), today)).append(" év");
            }
            b.append(", ").append("M".equals(profile.getSex()) ? "férfi" : "nő");
        }
        if (!withWeight) {
            return b.toString();
        }
        b.append("; mérés: ");
        // mezo-a64t: every figure on this line is one the model QUOTES BACK verbatim, so all of them
        // go through huNum (Hungarian comma, fixed precision) with the precision of the QUANTITY, not
        // of the stored value. The unrounded num() put "83.694 kg" and "heti -0.244 kg" into Hungarian
        // prose one card above a "4,5 óra" — a decimal point and gram precision nobody asked for.
        weightLogRepository.findFirstByCreatedByAndDeletedFalseOrderByDateDescCreatedAtDesc(userId)
                .ifPresentOrElse(
                        w -> b.append(ToolText.huWeight(w.getWeightKg()))
                                .append(" kg (").append(w.getDate()).append(')'),
                        () -> b.append(NO_DATA));
        b.append("; súlytrend: ");
        WeightTrendResponse trend = weightTrendService.computeTrend(userId);
        // empty series = no weigh-ins at all — the service's zeros would read as fabricated numbers
        if (trend.getLatestTrendKg() == null || trend.getEwmaSeries().isEmpty()) {
            b.append(NO_DATA);
        } else {
            b.append(ToolText.huWeight(trend.getLatestTrendKg())).append(" kg");
            // rates are only defined from 2+ distinct days (NONE = no slope yet)
            if (trend.getDataSufficiency() != WeightTrendResponse.DataSufficiencyEnum.NONE) {
                if (trend.getWeeklyRateKgPerWeek() != null) {
                    b.append(", heti ").append(ToolText.huRate(trend.getWeeklyRateKgPerWeek()))
                            .append(" kg (az összes eddigi mérésből számolt átlagos ütem");
                    if (trend.getWeeklyRatePctPerWeek() != null) {
                        b.append(", ").append(ToolText.huRate(trend.getWeeklyRatePctPerWeek())).append("%/hét");
                    }
                    b.append(')');
                }
            }
        }
        return b.toString();
    }

    private String goalBlock(UUID userId, LocalDate today) {
        GoalEntity goal = goalRepository.findByCreatedByAndStatusAndDeletedFalse(userId, "active")
                .stream().findFirst().orElse(null);
        if (goal == null) {
            return "[Cél] " + NO_DATA;
        }
        StringBuilder b = new StringBuilder("[Cél] ");
        b.append(goal.getTitle()).append(" (").append(huTrajectory(goal.getTrajectory())).append("): ")
                // mezo-a64t: a body weight, so huWeight — which already renders "?" for a null
                // target, exactly what the old ternary did by hand.
                .append(ToolText.huWeight(goal.getStartWeightKg())).append(" → ")
                .append(ToolText.huWeight(goal.getTargetWeightKg()))
                .append(" kg, ").append(goal.getStartDate()).append(" → ").append(goal.getTargetDate());
        long goalDays = goal.getTargetDate() == null ? 0 : ChronoUnit.DAYS.between(goal.getStartDate(), goal.getTargetDate());
        if (goalDays > 0 && goal.getStartWeightKg() != null && goal.getTargetWeightKg() != null
                && goal.getStartWeightKg().compareTo(goal.getTargetWeightKg()) != 0) {
            // without the planned pace "a terv szerint halad" was the model's own verdict (mezo-r36n9.573)
            b.append(" (egyenletes haladással ez heti ").append(ToolText.huRate(goal.getTargetWeightKg()
                    .subtract(goal.getStartWeightKg()).multiply(BigDecimal.valueOf(7))
                    .divide(BigDecimal.valueOf(goalDays), 2, java.math.RoundingMode.HALF_UP))).append(" kg)");
        }
        long week = ChronoUnit.DAYS.between(goal.getStartDate(), today) / 7 + 1;
        b.append(", ").append(week).append(". hét");
        GoalPrescriptionJson.Segment seg = GoalPrescriptionJson.currentSegment(goal.getPrescription(), week);
        if (seg != null) {
            b.append("; e heti recept: ").append(seg.kcal()).append(" kcal, ")
                    .append(seg.proteinG()).append(" g fehérje");
            if (seg.sleepTargetH() != null) {
                // mezo-a64t: sleep hours — the same quantity the [Regeneráció] block renders, so the
                // same precision; the kcal/protein figures beside it are integers and stay untouched.
                b.append(", alvás ").append(ToolText.huHours(seg.sleepTargetH())).append(" h");
            }
            if (seg.restDays() != null && !seg.restDays().isEmpty()) {
                b.append(", pihenőnap: ").append(seg.restDays().stream()
                        .map(ContextSnapshotAssembler::huDay).collect(Collectors.joining(", ")));
            }
        }
        if (goal.getMealsPerDay() != null) {
            b.append("; étkezés/nap: ").append(goal.getMealsPerDay());
        }
        // Day anchor is owned by the sleep goal (SleepAnchorPort), not the retired goal columns.
        // The resolver never returns empty (config ghost when no row), so these always render.
        SleepAnchorPort.SleepAnchor anchor = sleepAnchorPort.resolve(userId);
        b.append(", ébredés: ").append(anchor.wake().format(HH_MM))
                .append(", lefekvés: ").append(anchor.bed().format(HH_MM));
        return b.toString();
    }

    private String trainBlock(UUID userId, LocalDate today, OpenAreas notes) {
        StringBuilder b = new StringBuilder();
        mesoLine(b, userId, today);
        kimeloModLine(b, userId, today);
        // Dated resolution (mezo-xixu, the flagship fix): what's ACTUALLY on today/tomorrow,
        // not just the recurring weekly pattern below — the chat's #1 hallucination source.
        List<SportScheduleSlotResponse> sport = sportService.getSchedule(userId);
        PlanAhead ahead = planAhead(userId, today);
        b.append("; Ma (terv): ").append(dayLine(ahead, today, sport));
        b.append("; ").append(todayLoggedLine(userId, today, notes));
        b.append("; Holnap (terv): ").append(dayLine(ahead, today.plusDays(1), sport));
        // Recurring weekly pattern + backward digest — kept as TRAILING background context.
        List<GymScheduleSlotResponse> gym = gymScheduleService.getSchedule(userId);
        b.append("; gym-rend: ").append(gym.isEmpty() ? NO_DATA : gym.stream()
                .map(s -> huDay(s.getDayOfWeek()) + " " + s.getTime())
                .collect(Collectors.joining(", ")));
        boolean gymSlotToday = gym.stream()
                .anyMatch(s -> s.getDayOfWeek() != null && s.getDayOfWeek() == today.getDayOfWeek().getValue() - 1);
        if (gymSlotToday && !ahead.gym().containsKey(today)) {
            // the usual slot read as today's plan on a planned rest day (mezo-r36n9.573)
            b.append(" (szokásos idősáv; mára nincs gym-edzés a tervben)");
        }
        b.append("; sport-rend: ").append(sport.isEmpty() ? NO_DATA : sport.stream()
                .map(s -> huDay(s.getDayOfWeek()) + " " + s.getTime()
                        + (s.getKind() != null ? " " + s.getKind().getValue() : "")
                        + (s.getDurationMin() != null ? " (" + s.getDurationMin() + " perc)" : ""))
                .collect(Collectors.joining(", ")));
        if (ahead.running() == null) {
            b.append("; futásra nincs heti terv");
        }
        restOfWeekLine(b, ahead, today, sport);
        int digestDays = properties.snapshot().digestDays();
        LocalDate from = today.minusDays(digestDays - 1L);
        // Entities, not dates (mezo-d20.13): the digest now carries each session's closing note —
        // the user's own sentence about how it went, which no number in this block can convey.
        List<WorkoutSessionEntity> gymDone = workoutSessionRepository
                .findDoneInstancesBetween(userId, from, today);
        // A run logged on the phone is a sport session: it counts as a run, not as sport (mezo-r36n9.493), so this
        // line agrees with get_training_log(scope=run).
        var sportDone = sportSessionRepository
                .findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, from);
        int sportRuns = (int) sportDone.stream().filter(s -> TrainTools.SPORT_RUNNING.equals(s.getSport())).count();
        int sportCount = sportDone.size() - sportRuns;
        var runLogs = runSessionLogRepository
                .findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, from);
        int runCount = sportRuns + runLogs.size();
        // mezo-f1x1: the window is TRAILING (from = today - digestDays + 1), and an unlabelled
        // "elmúlt 7 nap" was re-attributed by the model to the calendar week: on a TUESDAY the
        // morning card said "a héten eddig egy gym edzést zártál és három sportalkalmad volt", while
        // by Tuesday morning the calendar week holds Monday alone — the counts were mostly LAST
        // week's. The inclusive bounds make the block state the period it actually covers, so there
        // is nothing left to re-attribute. Deliberately still a rolling window: other surfaces read
        // the same trailing digest, and a week-anchored variant is a separate change.
        b.append("; elmúlt ").append(digestDays).append(" nap (gördülő ablak, ").append(from)
                .append(" – ").append(today).append(", nem a naptári hét): ")
                .append(gymDone.size()).append(" gym-edzés");
        if (!gymDone.isEmpty()) {
            b.append(" (").append(gymDone.stream()
                    .map(w -> w.getDate() + workoutNoteSuffix(w, notes))
                    .collect(Collectors.joining(", "))).append(')');
        }
        b.append(", ").append(sportCount).append(" sportalkalom, ").append(runCount).append(" futás");
        // counts alone made the model guess when and how long (mezo-r36n9.573)
        List<Activity> done = new ArrayList<>();
        sportDone.forEach(s -> done.add(new Activity(s.getDate(),
                SportKindNames.of(s.getSport()), s.getDurationMin(), LoggedMovements.line(s))));
        runLogs.forEach(r -> done.add(new Activity(r.getDate(), "futás", r.getDurationMin(),
                "futás" + (r.getDurationMin() == null ? "" : " " + r.getDurationMin() + " perc"))));
        done.removeIf(a -> a.date().isAfter(today));
        done.sort(Comparator.comparing(Activity::date));
        if (!done.isEmpty()) {
            b.append("; sport és futás napra: ").append(done.stream()
                    .map(a -> a.date() + " " + huDay(a.date().getDayOfWeek().getValue() - 1) + " " + a.line())
                    .collect(Collectors.joining(", ")));
        }
        todayRunComparison(b, done, today);
        // the weekly plan stands beside the CALENDAR week: next to the rolling count it was told as "3 az 5-ből a héten"
        LocalDate monday = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        weeklyGymPlan(userId, gym).ifPresent(planned -> b.append("; gym ezen a naptári héten (hétfőtől): ")
                .append(workoutSessionRepository.findDoneInstancesBetween(userId, monday, today).size())
                .append(" elvégzett edzés (a futás és a sport nem ide számít), a terv heti ").append(planned).append(" alkalom"));
        return b.toString();
    }

    private record Activity(LocalDate date, String what, Integer minutes, String line) {
    }

    private static final Pattern SPLIT_PER_WEEK = Pattern.compile("(?<![\\d–-])(\\d+)×/hét");

    /** The sessions a week his plan means: the mesocycle's own "N×/hét", else the gym days of the weekly schedule. */
    private Optional<Integer> weeklyGymPlan(UUID userId, List<GymScheduleSlotResponse> gym) {
        Optional<Integer> split = mesocycleRepository.findByCreatedByAndStatusAndDeletedFalse(userId, "active")
                .stream().findFirst().map(MesocycleEntity::getSplit)
                .map(SPLIT_PER_WEEK::matcher).filter(java.util.regex.Matcher::find)
                .map(m -> Integer.parseInt(m.group(1)));
        if (split.isPresent()) {
            return split;
        }
        int days = (int) gym.stream().map(GymScheduleSlotResponse::getDayOfWeek).distinct().count();
        return days == 0 ? Optional.empty() : Optional.of(days);
    }

    /** Today's run against the earlier ones, stated — the model compared the minutes the wrong way round. */
    private static void todayRunComparison(StringBuilder b, List<Activity> done, LocalDate today) {
        List<Integer> todays = done.stream().filter(a -> "futás".equals(a.what()) && a.minutes() != null
                && today.equals(a.date())).map(Activity::minutes).toList();
        List<Integer> earlier = done.stream().filter(a -> "futás".equals(a.what()) && a.minutes() != null
                && a.date().isBefore(today)).map(Activity::minutes).toList();
        if (todays.size() != 1 || earlier.isEmpty()) {
            return;
        }
        int now = todays.getFirst();
        int min = Collections.min(earlier);
        int max = Collections.max(earlier);
        String verdict = now > max ? "a mai mindegyiknél hosszabb"
                : now < min ? "a mai mindegyiknél rövidebb"
                : min == max ? "ugyanolyan hosszú" : "a mai a korábbiak között van";
        b.append("; a mai futás ").append(now).append(" perc, a korábbiak ")
                .append(min == max ? String.valueOf(min) : min + "–" + max).append(" perc: ").append(verdict);
    }

    /** What the plan still holds between tomorrow and Sunday; said when there is nothing, so none is invented. */
    private static void restOfWeekLine(StringBuilder b, PlanAhead ahead, LocalDate today,
            List<SportScheduleSlotResponse> sport) {
        LocalDate sunday = today.with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY));
        if (!sunday.isAfter(today)) {
            return;
        }
        List<String> days = new ArrayList<>();
        for (LocalDate date = today.plusDays(1); !date.isAfter(sunday); date = date.plusDays(1)) {
            int dow = date.getDayOfWeek().getValue() - 1;
            List<String> parts = new ArrayList<>();
            if (ahead.gym().containsKey(date)) {
                parts.add("gym (" + ahead.gym().get(date).label() + ")");
            }
            LocalDate day = date;
            sport.stream()
                    .filter(s -> s.getDayOfWeek() != null && s.getDayOfWeek() == dow)
                    .filter(s -> !ahead.sportSkips().contains(dow, s.getTime(), day))
                    .forEach(s -> parts.add("sport: " + s.getSport()));
            runPart(ahead, date, dow).ifPresent(parts::add);
            if (!parts.isEmpty()) {
                days.add(huDay(dow) + " " + String.join(" + ", parts));
            }
        }
        b.append("; a hét hátralévő terve (holnaptól vasárnapig): ")
                .append(days.isEmpty() ? "nincs rögzítve" : String.join(", ", days));
    }

    /** The plan from today to Sunday (at least tomorrow), read once: the snapshot renders on every chat turn. */
    private record PlanAhead(Map<LocalDate, EffectivePlanService.PlannedSession> gym, RunningBlockEntity running,
            SportSlotSkipService.SportSkips sportSkips, PlannedSkipService.RunSkips runSkips) {
    }

    private PlanAhead planAhead(UUID userId, LocalDate today) {
        LocalDate sunday = today.with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY));
        LocalDate to = sunday.isAfter(today) ? sunday : today.plusDays(1);
        return new PlanAhead(effectivePlan.plannedSessions(userId, today, to),
                runningBlockRepository.findByCreatedByAndStatusAndDeletedFalse(userId, "active")
                        .stream().findFirst().orElse(null),
                sportSlotSkipService.skipsBetween(userId, today, to), plannedSkipService.skippedRuns(userId, today, to));
    }

    /**
     * Kihagyás S2 (mezo-q4xt2.2, task 6): the coach-tone line for kímélő mód — an OPEN recovery
     * period gets the "aktív" line (category, day index, estimate, and the explicit instruction
     * not to pressure the user about training); once it has ended, the comeback ramp gets its own
     * line while it is still in progress and not waived. NEVER rendered in
     * {@code ChatService.stableSystemPrompt} — this method only runs inside the per-turn snapshot.
     * Mutually exclusive: an open period always wins (the ramp only exists after one has ended).
     */
    private void kimeloModLine(StringBuilder b, UUID userId, LocalDate today) {
        Optional<RecoveryPeriodEntity> open = recoveryPeriodService.open(userId);
        if (open.isPresent()) {
            RecoveryPeriodEntity p = open.get();
            long dayIndex = ChronoUnit.DAYS.between(p.getStartDate(), today) + 1;
            b.append("; Kímélő mód aktív: ").append(huRecoveryCategory(p.getCategory())).append(", ")
                    .append(dayIndex).append(". nap, becslés: ").append(huRecoveryEstimate(p.getEstimate()))
                    .append(". Ne sürgesd az edzést, ne említs elmaradást; gyógyulás, pihenés, folyadék.");
            return;
        }
        recoveryPeriodService.latestEnded(userId).ifPresent(p -> {
            if (p.isComebackWaived()) {
                return;
            }
            RecoveryReturnPolicy.Decision decision =
                    RecoveryReturnPolicy.decide(p.getStartDate(), p.getEndedOn());
            int done = recoveryPeriodService.comebackSessionsDone(p, today);
            if (done < decision.rampSessions()) {
                b.append("; Visszatérés kímélő mód után: ").append(done).append('/')
                        .append(decision.rampSessions()).append(" könnyített edzés.");
            }
        });
    }

    /** {@link PlannedSkipEntity.Reason}'s four "serious" categories, in Hungarian (spec: task 6). */
    private static String huRecoveryCategory(PlannedSkipEntity.Reason category) {
        return switch (category) {
            case ILLNESS -> "Beteg";
            case STOMACH -> "Gyomorrontás";
            case INJURY -> "Sérülés";
            case TRAVEL -> "Úton";
            default -> category.name();
        };
    }

    /** {@link RecoveryPeriodEntity.Estimate} in Hungarian (spec: task 6). */
    private static String huRecoveryEstimate(RecoveryPeriodEntity.Estimate estimate) {
        return switch (estimate) {
            case TODAY -> "csak ma";
            case FEW_DAYS -> "2–3 nap";
            case WEEK -> "kb. egy hét";
            case UNKNOWN -> "nem tudni";
        };
    }

    /**
     * What is ACTUALLY logged for today (mezo-xrhd) — the antidote to reading the plan as history.
     * The dated "Ma (terv):" line above is a PLAN and nothing else; without this line beside it the
     * only completion signal was the trailing "elmúlt N nap" digest, which the companion-feed
     * midday note ignored, telling Daniel he was done with a workout he had not started. Gym uses
     * the same completed-instance signal as the habit metric "training_done_today"; sport and run
     * count today's own logs.
     */
    private String todayLoggedLine(UUID userId, LocalDate today, OpenAreas notes) {
        List<WorkoutSessionEntity> gymToday =
                workoutSessionRepository.findDoneInstancesBetween(userId, today, today);
        boolean gymDone = !gymToday.isEmpty();
        var sportDone = sportSessionRepository
                .findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, today)
                .stream().filter(s -> today.equals(s.getDate())).toList();
        long sportRuns = sportDone.stream().filter(s -> TrainTools.SPORT_RUNNING.equals(s.getSport())).count();
        long sportToday = sportDone.size() - sportRuns;
        long runToday = sportRuns + runSessionLogRepository
                .findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, today)
                .stream().filter(r -> today.equals(r.getDate())).count();
        String gym = gymDone
                ? "elvégezve" + gymToday.stream().map(w -> workoutNoteSuffix(w, notes))
                        .collect(Collectors.joining())
                : "nincs elvégzett edzés";
        return "Ma eddig naplózva: gym: " + gym
                + "; sport: " + sportToday + " alkalom" + named(sportDone, false)
                + "; futás: " + runToday + " alkalom" + named(sportDone, true);
    }

    /** " (síelés 12:25, 70 perc)" — the counted sessions themselves, so the model never has to guess which they were. */
    private static String named(List<SportSessionEntity> sessions, boolean runs) {
        String all = sessions.stream().filter(s -> runs == TrainTools.SPORT_RUNNING.equals(s.getSport()))
                .map(LoggedMovements::line).collect(Collectors.joining("; "));
        return all.isEmpty() ? "" : " (" + all + ")";
    }

    /**
     * One day's DATED resolution — the active meso's template day for that HU weekday (present ⇒
     * GYM, absent ⇒ REST; meso-template-based, no gym_schedule_slot needed), any recurring
     * sport-schedule slot on that weekday, and the active running block's prescribed session for
     * that weekday (best-effort — absent block/week renders nothing, never fabricated).
     *
     * <p>Ma: and Holnap: share this ONE method (mezo-ajp): they used to be two near-identical
     * renderers that had drifted apart — "Ma" resolved gym only, so today's sport and run were
     * invisible and the model had to re-derive them from the trailing weekly "sport-rend" pattern,
     * the very hallucination path the dated resolution exists to remove.
     *
     * <p>Deliberately does NOT call {@link WorkoutService#getToday}: that method is
     * write-transactional (auto-closes stale instances, ensures closing exercises) and the snapshot
     * renders on every chat turn — a read triggering writes on every turn would violate this
     * assembler's read-only contract.
     */
    private static String dayLine(PlanAhead ahead, LocalDate date, List<SportScheduleSlotResponse> sport) {
        int dow = date.getDayOfWeek().getValue() - 1; // 0=Hét..6=Vas (schedule-slot convention)
        List<String> parts = new ArrayList<>();
        // The effective plan (B7 K3, mezo-r36n9.17): a moved session on its new day, the per-date lighten overlay
        // (mezo-d58h.5, same floor as WorkoutService.getToday) and then the ledger's accepted lighten. An empty
        // template day reads as a rest day, as before.
        // mezo-4qu: the gym half comes from the SHARED ToolText.gymLine, the same way the sport half
        // comes from ToolText.sportLine — the criterion that a present-but-EMPTY meso template day
        // is a REST day (the mezo-650a weekend-training hallucination) now lives in ONE place, so
        // this renderer and TrainTools#dayContentLine cannot drift apart again.
        Optional<EffectivePlanService.PlannedSession> planned = Optional.ofNullable(ahead.gym().get(date));
        parts.add(ToolText.gymLine(
                planned.map(EffectivePlanService.PlannedSession::label).orElse(null),
                planned.map(p -> p.exercises().stream()
                        .map(e -> ToolText.exerciseLine(e.getName(), p.sets(e), e.getRepMin(), e.getRepMax()))
                        .toList()).orElse(List.of())));
        sport.stream()
                .filter(s -> s.getDayOfWeek() != null && s.getDayOfWeek() == dow)
                .filter(s -> !ahead.sportSkips().contains(dow, s.getTime(), date))
                .forEach(s -> parts.add(ToolText.sportLine(s.getSport(), s.getTime(),
                        s.getKind() == null ? null : s.getKind().getValue(), s.getDurationMin())));
        runPart(ahead, date, dow).ifPresent(parts::add);
        return String.join(", ", parts);
    }

    /** The active running block's prescribed session for weekday {@code dow}, if the plan has one. */
    private static Optional<String> runPart(PlanAhead ahead, LocalDate date, int dow) {
        RunningBlockEntity block = ahead.running();
        if (block == null || block.getStructure() == null || block.getWeeks() == null || block.getWeeks() <= 0
                || block.getStartDate() == null) {
            return Optional.empty();
        }
        // the block-week the DATE is in (a block that starts midweek turns over before Sunday), as TrainTools does it
        long week = Math.clamp(ChronoUnit.DAYS.between(block.getStartDate(), date) / 7 + 1, 1, block.getWeeks());
        return block.getStructure().weeks().stream()
                .filter(w -> w.weekNumber() != null && w.weekNumber() == week)
                .findFirst()
                .flatMap(w -> w.sessions().stream()
                        .filter(s -> s.dayOfWeek() != null && s.dayOfWeek() == dow)
                        .findFirst())
                .filter(s -> !ahead.runSkips().contains(date, s.key()))
                .map(s -> "futás: " + s.label());
    }

    /**
     * [Napi gyakorlat]: habit-chain strength ({@link HabitService#summary}, read-only), the
     * standing creed / today's foci / evening reflection (Intention), and whether today's
     * napzárás is closed (Ritual). {@code HabitService}/{@code IntentionService}/
     * {@code RitualService} each carry their own feature switch (HABIT_SWITCH/INTENTION_SWITCH/
     * RITUAL_SWITCH) independent of COMPANION_SWITCH, so each is read defensively via
     * {@link ObjectProvider}. Honest absence per part, never fabricated. (The daily-quest count
     * and the [Növekedés] XP block left with the XP world, mezo-r36n9.97.5.)
     */
    private String practiceBlock(UUID userId, LocalDate today) {
        HabitService habitSvc = habitService.getIfAvailable();
        HabitSummaryResponse habits = habitSvc == null ? null : habitSvc.summary(userId);
        StringBuilder b = new StringBuilder("[Napi gyakorlat] szokás-lánc: ");
        if (habits == null) {
            b.append(NO_DATA);
        } else {
            b.append("reggeli ").append(habits.getPerfectMorningDays30())
                    .append(", esti ").append(habits.getPerfectEveningDays30())
                    .append(" tökéletes nap (30 nap)");
        }

        IntentionService intentionSvc = intentionService.getIfAvailable();
        IntentionDayResponse intention = intentionSvc == null ? null : intentionSvc.getDay(userId, today);
        b.append("; hitvallás: ").append(intention == null || intention.getCreed() == null
                ? NO_DATA : intention.getCreed());
        b.append(", mai fókusz: ").append(intention == null || intention.getFoci().isEmpty() ? NO_DATA
                : intention.getFoci().stream().map(IntentionFocusResponse::getText)
                        .collect(Collectors.joining(", ")));
        if (intention != null && intention.getReflection() != null) {
            b.append(", esti reflexió: ").append(huReflection(intention.getReflection()));
        }

        RitualService ritualSvc = ritualService.getIfAvailable();
        RitualDayResponse ritual = ritualSvc == null ? null : ritualSvc.getDay(userId, today);
        b.append("; napzárás: ").append(ritual == null ? NO_DATA
                : (Boolean.TRUE.equals(ritual.getClosed()) ? "zárva" : "nyitva"));
        return b.toString();
    }

    /** Delegates to {@link ToolText#huTrajectory} (mezo-padz): {@code GoalTools} renders the same
     *  goal line from the same raw {@code cut|bulk|maintain}, and a private copy here is exactly
     *  how the two wordings would drift apart. Kept as a named method so {@link #goalBlock} still
     *  reads as prose. */
    private static String huTrajectory(String trajectory) {
        return ToolText.huTrajectory(trajectory);
    }

    /** Raw enum value ("yes"/"partial"/"no") would leak English into an otherwise-Hungarian block. */
    private static String huReflection(IntentionDayResponse.ReflectionEnum reflection) {
        return switch (reflection) {
            case YES -> "igen";
            case PARTIAL -> "részben";
            case NO -> "nem";
        };
    }

    private String fuelBlock(UUID userId, LocalDate today) {
        FuelDayResponse day = fuelDayService.getDay(userId, today);
        MacroSet c = day.getConsumed();
        MacroSet t = day.getTargets();
        StringBuilder b = new StringBuilder("[Mai üzemanyag] ");
        if (day.getFuelMode() == FuelDayResponse.FuelModeEnum.GUIDANCE) {
            // Kihagyás S3: a sick day has no calorie target to print — only what was eaten.
            b.append(FuelModeText.guidanceLine(day));
        } else {
            b.append(ToolText.num(c.getKcal())).append('/').append(ToolText.num(t.getKcal())).append(" kcal, fehérje ")
                    .append(ToolText.num(c.getP())).append('/').append(ToolText.num(t.getP())).append(" g, szénhidrát ")
                    .append(ToolText.num(c.getC())).append('/').append(ToolText.num(t.getC())).append(" g, zsír ")
                    .append(ToolText.num(c.getF())).append('/').append(ToolText.num(t.getF())).append(" g, víz ")
                    .append(ToolText.num(c.getWater())).append('/').append(ToolText.num(t.getWater())).append(" ml")
                    .append(FuelModeText.suffix(day))
                    .append(fuelGap(c, t));
        }
        ProtocolResponse active = protocolService.getView(userId).getActive();
        // mezo-padz: the protocol has NO name — the contract (api/feature/fuel/fuel.yml,
        // ProtocolResponse) carries id/version/builtAt/status/items and nothing name-like, so a
        // version number was the entire label. The model filled that gap by borrowing the GOAL's
        // title and wrote "a Lean Gain protokollod szerint" about a protocol with no such name.
        // Stating the absence closes the gap; inventing a name here would only move the fiction.
        b.append("; protokoll: ").append(active == null ? NO_DATA
                : "v" + active.getVersion() + " aktív (nincs neve — csak a verziószám azonosítja)");
        b.append(", mai bevitel: ").append(intakeService.listForDay(userId, today).getIntakes().size());
        if (day.getFuelMode() != FuelDayResponse.FuelModeEnum.GUIDANCE) {
            b.append(FuelModeText.skips(plannedSkipService.mealSkipsOn(userId, today)));
        }
        return b.toString();
    }

    /** The protein gap worked out here: the model called a snack enough with 200 g still missing (mezo-r36n9.573). */
    private static String fuelGap(MacroSet consumed, MacroSet target) {
        if (consumed.getKcal() == null || consumed.getKcal().signum() == 0) {
            return "; ma még nincs étel beírva (ez a naplóról szól)";
        }
        if (consumed.getP() == null || target.getP() == null || target.getP().signum() <= 0
                || consumed.getP().compareTo(target.getP()) >= 0) {
            return "";
        }
        long share = Math.round(consumed.getP().doubleValue() * 100 / target.getP().doubleValue());
        return "; a fehérjecélnak eddig " + share + "%-a van beírva, még hiányzik "
                + ToolText.num(target.getP().subtract(consumed.getP())) + " g";
    }

    private String medicationBlock(UUID userId, LocalDate today) {
        MedicationEntity med =
                medicationRepository.findFirstByCreatedByAndActiveTrueAndDeletedFalse(userId).orElse(null);
        if (med == null) {
            return "[Gyógyszer] " + NO_DATA;
        }
        MedicationCycle cycle = medicationCycleService.derive(userId, med, today);
        if (cycle.cycleDay() == 0) {
            // honest zero — active med but no recorded dose to anchor the cycle
            return "[Gyógyszer] " + med.getName() + ": nincs rögzített dózis";
        }
        return "[Gyógyszer] " + med.getName() + ": ciklus " + cycle.cycleDay() + ". nap ("
                + cycle.phaseLabel() + ")";
    }

    private String recoveryBlock(UUID userId, LocalDate today, boolean withSleep, OpenAreas notes) {
        StringBuilder b = new StringBuilder("[Regeneráció]");
        if (withSleep) {
            b.append(" alvás");
            SleepLogEntity sleep =
                    sleepLogRepository.findFirstByCreatedByAndDeletedFalseOrderByDateDesc(userId).orElse(null);
            if (sleep == null) {
                b.append(": ").append(NO_DATA);
            } else {
                // mezo-a64t: sleep hours are quoted back to the user; mezo-b6zt: the denominator was
                // a hardcoded "/5" against a 1..10 contract scale, so an 8 reached the prompt as "8/5".
                b.append(" (").append(sleep.getDate()).append("): ")
                        .append(ToolText.huHours(sleep.getDurationH())).append(" h");
                String quality = ToolText.sleepQuality(sleep.getQuality());
                if (quality != null) {
                    b.append(", minőség ").append(quality);
                }
                b.append(staleness(sleep.getDate(), today));
            }
            b.append(";");
        }
        b.append(" check-in");
        CheckInEntity checkIn = checkInRepository
                .findFirstByCreatedByAndDeletedFalseOrderByDateDescSlotTimeDesc(userId).orElse(null);
        if (checkIn == null) {
            b.append(": ").append(NO_DATA);
        } else if (!today.equals(checkIn.getDate())) {
            // mezo-xrhd: the latest check-in EVER used to render with its date and nothing else, so
            // "no check-in today" was something the model had to derive — and silently didn't. The
            // last check-in's values and note stay in the payload: they are still real context.
            b.append(": MA MÉG NINCS (utolsó: ").append(checkIn.getDate()).append(' ')
                    .append(checkIn.getSlotTime()).append(" — ").append(checkInValues(checkIn, notes))
                    .append(')').append(staleness(checkIn.getDate(), today));
        } else {
            b.append(" (").append(checkIn.getDate()).append(' ').append(checkIn.getSlotTime()).append("): ")
                    .append(checkInValues(checkIn, notes));
            b.append(earlierTodayLine(userId, today, checkIn));
        }
        return b.toString();
    }

    /** " (3 napja, nem friss)" for a reading older than yesterday; a stale night was told as last night's. */
    private static String staleness(LocalDate date, LocalDate today) {
        long days = ChronoUnit.DAYS.between(date, today);
        return days > 1 ? " (" + days + " napja, nem friss)" : "";
    }

    /**
     * Check-in 2.0 (mezo-ck2, spec §3.1): the day-level line — today's OTHER check-ins, not just
     * the latest, so a morning "fáj a térdem" or a 10:00 hunger answer is still visible to the
     * model after the afternoon slot is saved. Values only: the note cap stays the latest row's
     * (the snapshot's note budget is unchanged). An earlier slot with nothing answered is skipped.
     */
    private String earlierTodayLine(UUID userId, LocalDate today, CheckInEntity latest) {
        List<String> earlier = new ArrayList<>();
        for (CheckInEntity c : checkInRepository.findByCreatedByAndDateOrderBySlotTime(userId, today)) {
            if (c.getId() != null && c.getId().equals(latest.getId())) {
                continue;
            }
            String values = CheckInText.render(c);
            if (!values.isEmpty()) {
                earlier.add(c.getSlotTime() + " — " + values);
            }
        }
        return earlier.isEmpty() ? "" : "; ma korábban: " + String.join("; ", earlier);
    }

    /**
     * The workout's closing note as a quoted suffix, or "" when there is none (mezo-d20.13).
     *
     * <p>Reads {@code closingNote}, NOT {@code note}: the same table holds template rows whose
     * {@code note} is the mesocycle PLAN's day note, and rendering that here would pass plan text
     * off as something that happened.
     *
     * <p>Verbatim and merely TRUNCATED, never summarized — an LLM-shortened version of the user's
     * own sentence loses exactly the numbers, hedges and specifics that make it worth carrying.
     * An absent or blank note renders nothing at all: ADR 0010, the snapshot never remarks on
     * what the user chose not to write.
     */
    private String workoutNoteSuffix(WorkoutSessionEntity workout, OpenAreas notes) {
        int max = properties.snapshot().workoutNoteMaxChars();
        String note = workout.getClosingNote();
        if (max == 0 || note == null || note.isBlank()) {
            return "";
        }
        // review 2026-12-27, A3: his own sentence follows the sensitivity gate here too (health stays open)
        String trimmed = SensitivityGate.note(notes, note.strip());
        return " — \"" + (trimmed.length() <= max ? trimmed : trimmed.substring(0, max) + "…") + '"';
    }

    /**
     * One check-in's rendered values — shared by the today and the MA MÉG NINCS branch above.
     *
     * <p>Since Check-in 2.0 (mezo-ck2) every answered item renders through the shared
     * {@link CheckInText} — the same line the daily summary, the {@code get_recovery} tool and the
     * meal coach print, so no two prompts describe one row differently (the mezo-b6zt lesson). An
     * unanswered item is omitted, never defaulted; a slot with nothing answered renders the honest
     * {@link #NO_DATA}.
     */
    private String checkInValues(CheckInEntity checkIn, OpenAreas notes) {
        String values = CheckInText.render(checkIn);
        StringBuilder b = new StringBuilder(values.isEmpty() ? NO_DATA : values);
        if (checkIn.getNote() != null && !checkIn.getNote().isBlank()) {
            int max = properties.snapshot().checkinNoteMaxChars();
            String note = SensitivityGate.note(notes, checkIn.getNote()); // review 2026-12-27, A3
            b.append(", megjegyzés: \"")
                    .append(note.length() <= max ? note : note.substring(0, max) + "…").append('"');
        }
        return b.toString();
    }

    private static String huDay(Integer dayOfWeek) {
        return dayOfWeek != null && dayOfWeek >= 0 && dayOfWeek < 7 ? HU_DAYS.get(dayOfWeek) : "?";
    }
}
