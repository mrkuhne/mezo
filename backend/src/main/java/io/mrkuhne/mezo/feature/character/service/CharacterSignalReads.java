package io.mrkuhne.mezo.feature.character.service;

import io.mrkuhne.mezo.api.dto.Macros;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.PainRegion;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepGoalEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepGoalRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.character.detector.DetectorInput;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ToolCallsEnvelope;
import io.mrkuhne.mezo.feature.companion.reflection.entity.TextSignalEntity;
import io.mrkuhne.mezo.feature.companion.reflection.repository.TextSignalRepository;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.fuel.entity.ProtocolEntity;
import io.mrkuhne.mezo.feature.fuel.entity.ProtocolItemEntity;
import io.mrkuhne.mezo.feature.fuel.entity.SupplementIntakeEntity;
import io.mrkuhne.mezo.feature.fuel.repository.ProtocolItemRepository;
import io.mrkuhne.mezo.feature.fuel.repository.ProtocolRepository;
import io.mrkuhne.mezo.feature.fuel.repository.SupplementIntakeRepository;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.goal.repository.GoalRepository;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.intention.entity.DailyIntentionEntity;
import io.mrkuhne.mezo.feature.intention.entity.IntentionFocusEntity;
import io.mrkuhne.mezo.feature.intention.repository.DailyIntentionRepository;
import io.mrkuhne.mezo.feature.intention.repository.IntentionFocusRepository;
import io.mrkuhne.mezo.feature.journal.entity.DecisionEntryEntity;
import io.mrkuhne.mezo.feature.journal.entity.GratitudeEntryEntity;
import io.mrkuhne.mezo.feature.journal.entity.JournalEntryEntity;
import io.mrkuhne.mezo.feature.journal.repository.DecisionEntryRepository;
import io.mrkuhne.mezo.feature.journal.repository.GratitudeEntryRepository;
import io.mrkuhne.mezo.feature.journal.repository.JournalEntryRepository;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemEntity;
import io.mrkuhne.mezo.feature.meal.mapper.MealMapper;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.meal.repository.WaterLogRepository;
import io.mrkuhne.mezo.feature.medication.entity.MedicationEntity;
import io.mrkuhne.mezo.feature.medication.repository.MedicationRepository;
import io.mrkuhne.mezo.feature.medication.service.MedicationCycleService;
import io.mrkuhne.mezo.feature.medication.service.dto.MedicationCycle;
import io.mrkuhne.mezo.feature.needs.config.NeedsProperties;
import io.mrkuhne.mezo.feature.needs.entity.NeedsDayEntity;
import io.mrkuhne.mezo.feature.needs.repository.NeedsDayRepository;
import io.mrkuhne.mezo.feature.nutrition.config.NutritionTargetsProperties;
import io.mrkuhne.mezo.feature.nutrition.service.PersonalNutritionFallback;
import io.mrkuhne.mezo.feature.nutrition.service.DayTargetProjector;
import io.mrkuhne.mezo.feature.nutrition.service.EnergyBase;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.train.port.TrainDayAdjustmentPort;
import io.mrkuhne.mezo.feature.train.service.BlockDaysReader;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseFeedbackEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.GymScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.RunSessionLogEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseFeedbackRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.GymScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.RecoveryFuelMode;
import io.mrkuhne.mezo.feature.train.service.RecoveryPeriodService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The single cross-feature read composer for the detector framework (Karakter spec §5, mezo-1gim.3):
 * assembles a {@link DetectorInput} slice from meal, check-in, weight, journal, gym, sport, run,
 * sleep, and mesocycle data, mirroring the read-only cross-feature repository access pattern used
 * by {@code ContextSnapshotAssembler} (feature/companion).
 *
 * <p><b>Catch-up honesty:</b> every read is bounded above by {@code day} — either directly via the
 * range finder's upper bound, or (where a finder only bounds below, e.g. the weight read) by an
 * in-memory filter — so a catch-up run for a past {@code day} never leaks data logged afterwards
 * into the slice.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.CHARACTER_SWITCH, havingValue = "true")
public class CharacterSignalReads {

    private static final int WINDOW_DAYS = 14;
    private static final int TREND_WEEKS = 8;
    private static final String PHASE_DELOAD = "Deload";
    private static final int EVIDENCE_CHARS = 120;
    private static final String CHAT_ROLE_USER = "user";
    private static final String CHAT_ROLE_ASSISTANT = "assistant";
    private static final String GENRE_EVENT = "esemeny";
    private static final String GENRE_REFLECTION = "reflexio";

    private final MealRepository mealRepository;
    private final MealMapper mealMapper;
    private final AiMessageRepository aiMessageRepository;
    private final WeightLogRepository weightLogRepository;
    private final CheckInRepository checkInRepository;
    private final JournalEntryRepository journalEntryRepository;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final ExerciseSetRepository exerciseSetRepository;
    private final ExerciseFeedbackRepository exerciseFeedbackRepository;
    private final ExerciseRepository exerciseRepository;
    private final SportSessionRepository sportSessionRepository;
    private final RunSessionLogRepository runSessionLogRepository;
    private final SleepLogRepository sleepLogRepository;
    private final MesocycleRepository mesocycleRepository;
    private final GymScheduleSlotRepository gymScheduleSlotRepository;
    private final TrainDayAdjustmentPort dayAdjustments;
    private final BlockDaysReader blockDays;
    private final WaterLogRepository waterLogRepository;
    private final GoalRepository goalRepository;
    private final NutritionTargetsProperties nutritionTargets;
    private final PersonalNutritionFallback personalFallback;
    private final WorkoutWindowQueryService workoutWindowQueryService;
    private final ProtocolRepository protocolRepository;
    private final ProtocolItemRepository protocolItemRepository;
    private final SupplementIntakeRepository supplementIntakeRepository;
    private final PantryItemRepository pantryItemRepository;
    private final MedicationRepository medicationRepository;
    private final MedicationCycleService medicationCycleService;
    private final IntentionFocusRepository intentionFocusRepository;
    private final DailyIntentionRepository dailyIntentionRepository;
    private final DecisionEntryRepository decisionEntryRepository;
    private final GratitudeEntryRepository gratitudeEntryRepository;
    private final NeedsDayRepository needsDayRepository;
    private final NeedsProperties needsProperties;
    private final MentionRepository mentionRepository;
    private final CharacterMetaReads metaReads;
    private final SleepGoalRepository sleepGoalRepository;
    private final TextSignalRepository textSignalRepository;
    private final LearningPauseService learningPause;
    private final HabitDayRepository habitDayRepository;
    /** Kihagyás S3: the one central read of kímélő-mód days (train, never the reverse). */
    private final RecoveryPeriodService recoveryPeriodService;

    /**
     * Round 4 (mezo-1gim.15): {@code gatherChatToolCalls} lazily navigates {@code AiMessageEntity
     * .getConversation()} for the title preview, which needs an open Hibernate session across the
     * whole method — normally guaranteed because the production caller ({@code
     * CharacterObservationService.generateForDay}) is itself {@code @Transactional}, but not when this method
     * is invoked directly (e.g. {@code CharacterSignalReadsIT}). Read-only self-transaction closes
     * that gap without changing behaviour for the already-transactional caller (it simply joins).
     */
    @Transactional(readOnly = true)
    public DetectorInput gather(UUID owner, LocalDate day) {
        LocalDate windowStart = day.minusDays(WINDOW_DAYS - 1);
        LocalDate trendStart = day.minusWeeks(TREND_WEEKS).plusDays(1);

        List<MealEntity> meals = mealRepository.findWithItemsBetween(owner, trendStart, day);
        List<DetectorInput.MealDayPoint> mealDays = gatherMealDays(owner, meals, trendStart, day);
        // Presence comes from the RAW meals: a kímélő-mód day is unjudged, not unlogged.
        Set<LocalDate> mealDates = meals.stream()
                .map(MealEntity::getMealDate)
                .filter(d -> !d.isBefore(windowStart))
                .collect(java.util.stream.Collectors.toCollection(HashSet::new));

        List<CheckInEntity> checkins =
                checkInRepository.findByCreatedByAndDeletedFalseAndDateBetween(owner, trendStart, day);
        Map<LocalDate, Integer> checkinCounts = new HashMap<>();
        for (LocalDate d = windowStart; !d.isAfter(day); d = d.plusDays(1)) {
            checkinCounts.put(d, 0); // an entry for EVERY day of the 14-day window, zeros included
        }
        for (CheckInEntity c : checkins) {
            if (!c.getDate().isBefore(windowStart) && !c.getDate().isAfter(day)) {
                checkinCounts.merge(c.getDate(), 1, Integer::sum);
            }
        }
        List<DetectorInput.CheckinDayPoint> checkinDays = toCheckinDays(checkins);

        List<DetectorInput.WaterDayPoint> waterDays = gatherWaterDays(owner, trendStart, day);

        List<DetectorInput.WeightPoint> weights = weightLogRepository
                .findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(owner, windowStart)
                .stream()
                // The finder only bounds below (>= windowStart); during catch-up runs for a past
                // `day`, entries logged AFTER `day` would otherwise leak into the window and
                // distort under-logging's first-vs-last delta, so bound above in memory here.
                .filter(w -> !w.getDate().isAfter(day))
                .map(w -> new DetectorInput.WeightPoint(w.getDate(), w.getWeightKg()))
                .sorted(Comparator.comparing(DetectorInput.WeightPoint::date))
                .toList();

        Map<LocalDate, List<String>> journalTexts = new HashMap<>();
        var pausedJournal = pausedFrom(owner, windowStart);
        for (JournalEntryEntity entry : journalEntryRepository
                .findByCreatedByAndOccurredOnBetweenAndDeletedFalseOrderByOccurredOnDescCreatedAtDesc(
                        owner, windowStart, day)) {
            if (pausedJournal.test(entry.getCreatedAt()) || learningPause.isTainted("journal_entry", entry.getId())) {
                continue;
            }
            journalTexts.computeIfAbsent(entry.getOccurredOn(), k -> new ArrayList<>())
                    .add(entry.getText());
        }

        List<DetectorInput.GymDay> gymEightWeeks = gatherGymDays(owner, trendStart, day);
        List<DetectorInput.GymDay> gymDays = gymEightWeeks.stream()
                .filter(g -> !g.date().isBefore(windowStart))
                .toList();

        List<DetectorInput.SportPoint> sportSessions = sportSessionRepository
                .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, windowStart, day)
                .stream()
                .map(this::toSportPoint)
                .toList();

        List<DetectorInput.RunPoint> runsEightWeeks = runSessionLogRepository
                .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, trendStart, day)
                .stream()
                .map(this::toRunPoint)
                .toList();
        List<DetectorInput.RunPoint> runLogs = runsEightWeeks.stream()
                .filter(r -> !r.date().isBefore(windowStart))
                .toList();

        List<DetectorInput.SleepPoint> sleepEightWeeks = sleepLogRepository
                .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, trendStart, day)
                .stream()
                .map(this::toSleepPoint)
                .toList();
        List<DetectorInput.SleepPoint> sleepPoints = sleepEightWeeks.stream()
                .filter(s -> !s.date().isBefore(windowStart))
                .toList();

        DetectorInput.MesoContext meso = gatherMeso(owner, windowStart, trendStart, day);

        DetectorInput.StackContext stack = gatherStack(owner, meals, trendStart, day);
        DetectorInput.MedContext medCycle = gatherMedCycle(owner, trendStart, day);

        List<DetectorInput.IntentionDayPoint> intentionDays =
                gatherIntentionDays(owner, trendStart, day);
        List<DetectorInput.DecisionPoint> decisions = gatherDecisions(owner, day);
        List<DetectorInput.GratitudePoint> gratitudes = gatherGratitudes(owner, trendStart, day);
        DetectorInput.NeedsContext needs = gatherNeeds(owner, trendStart, day);

        List<DetectorInput.CheckinSlotPoint> checkinSlots = toCheckinSlots(checkins);
        List<LocalDateTime> userChatTimes = gatherUserChatTimes(owner, trendStart, day);
        List<DetectorInput.LogLatencyPoint> logLatencies =
                gatherLogLatencies(owner, trendStart, day);
        List<DetectorInput.MentionPoint> mentions = gatherMentions(owner, trendStart, day);
        List<DetectorInput.ChatToolCallPoint> chatToolCalls = gatherChatToolCalls(owner, trendStart, day);

        return new DetectorInput(day, mealDates, checkinCounts, weights, journalTexts,
                gymDays, sportSessions, runLogs, sleepPoints, meso,
                new DetectorInput.TrendWindow(runsEightWeeks, gymEightWeeks,
                        mealDays, waterDays, stack, checkinDays, medCycle,
                        sleepEightWeeks, intentionDays, decisions, gratitudes, needs,
                        checkinSlots, userChatTimes, logLatencies, mentions, chatToolCalls,
                        metaReads.gather(owner, trendStart, day),
                        sleepGoalMinutes(owner),
                        gatherTextMoods(owner, trendStart, day),
                        gatherHabitDays(owner, trendStart, day)));
    }

    /** The CURRENT sleep goal's target; null without a goal. A config row with no history, so a
     *  catch-up run reads today's value — {@code sleep-need} only proposes against it. */
    private Integer sleepGoalMinutes(UUID owner) {
        return sleepGoalRepository.findByCreatedByAndDeletedFalse(owner)
                .map(SleepGoalEntity::getTargetMinutes)
                .orElse(null);
    }

    /**
     * Per-day text mood on the signal's OWN 1..5 scale, following {@code TextSignalSeriesService}'s
     * two rules (read inline, because that service is gated on the companion/reflection switches):
     * ONE signal per {@code (source_kind, source_id)} — the newest version — and only {@code sure}
     * rows contribute a number. A signal extracted after {@code to} is dropped (catch-up honesty).
     */
    private List<DetectorInput.TextMoodPoint> gatherTextMoods(UUID owner, LocalDate from, LocalDate to) {
        Map<String, TextSignalEntity> newest = new LinkedHashMap<>();
        for (TextSignalEntity signal : textSignalRepository
                .findByCreatedByAndOccurredOnBetweenAndDeletedFalseOrderByOccurredOnAscVersionDesc(owner, from, to)) {
            LocalDate writtenOn = localDate(signal.getCreatedAt());
            if (writtenOn != null && writtenOn.isAfter(to)) {
                continue;
            }
            newest.putIfAbsent(signal.getSourceKind() + ':' + signal.getSourceId(), signal);
        }
        Map<LocalDate, List<Integer>> perDay = new TreeMap<>();
        for (TextSignalEntity signal : newest.values()) {
            if (signal.isSure() && signal.getMood() != null) {
                perDay.computeIfAbsent(signal.getOccurredOn(), k -> new ArrayList<>()).add(signal.getMood());
            }
        }
        List<DetectorInput.TextMoodPoint> out = new ArrayList<>();
        for (Map.Entry<LocalDate, List<Integer>> e : perDay.entrySet()) {
            int sum = e.getValue().stream().mapToInt(Integer::intValue).sum();
            out.add(new DetectorInput.TextMoodPoint(e.getKey(), BigDecimal.valueOf(sum)
                    .divide(BigDecimal.valueOf(e.getValue().size()), 2, RoundingMode.HALF_UP)));
        }
        return List.copyOf(out);
    }

    /** Habit rows per day: planned = every row, done = rows done AS OF {@code to} (a completion
     *  stamped after the observed day had not happened yet during a catch-up run). */
    private List<DetectorInput.HabitDayPoint> gatherHabitDays(UUID owner, LocalDate from, LocalDate to) {
        Map<LocalDate, int[]> byDate = new TreeMap<>();
        for (HabitDayEntity h : habitDayRepository.findByCreatedByAndHabitDateBetween(owner, from, to)) {
            int[] counts = byDate.computeIfAbsent(h.getHabitDate(), k -> new int[2]);
            counts[0]++;
            LocalDate doneOn = localDate(h.getDoneAt());
            if (HabitDayEntity.STATUS_DONE.equals(h.getStatus()) && (doneOn == null || !doneOn.isAfter(to))) {
                counts[1]++;
            }
        }
        List<DetectorInput.HabitDayPoint> out = new ArrayList<>();
        byDate.forEach((d, c) -> out.add(new DetectorInput.HabitDayPoint(d, c[0], c[1])));
        return List.copyOf(out);
    }

    /** People mentions in the window, {@code ts} → local date; bounded above by the end of {@code to}. */
    private List<DetectorInput.MentionPoint> gatherMentions(UUID owner, LocalDate from, LocalDate to) {
        Instant fromInstant = from.atStartOfDay(ZoneId.systemDefault()).toInstant();
        Instant toExclusive = to.plusDays(1).atStartOfDay(ZoneId.systemDefault()).toInstant();
        return mentionRepository
                .findByCreatedByAndTsGreaterThanEqualAndTsLessThanAndDeletedFalse(owner, fromInstant, toExclusive)
                .stream()
                .map(m -> new DetectorInput.MentionPoint(localDate(m.getTs()), m.getPersonId(),
                        m.getContextLabel(), m.isFlagged()))
                .sorted(Comparator.comparing(DetectorInput.MentionPoint::date))
                .toList();
    }

    /** Every executed tool call on the assistant rows in the window — the deterministic topic
     *  proxy (round-4 spec §5.4). One point per call; the conversation title rides along as
     *  bounded evidence. Rows without tool calls contribute nothing. */
    private List<DetectorInput.ChatToolCallPoint> gatherChatToolCalls(UUID owner, LocalDate from, LocalDate to) {
        Instant fromInstant = from.atStartOfDay(ZoneId.systemDefault()).toInstant();
        Instant toExclusive = to.plusDays(1).atStartOfDay(ZoneId.systemDefault()).toInstant();
        List<DetectorInput.ChatToolCallPoint> out = new ArrayList<>();
        var pausedChat = pausedFrom(owner, from);
        // mezo-o8tcu: live conversations only — a message left behind by a soft-deleted
        // conversation failed this whole nightly pass for 49 nights (dangling title proxy).
        for (AiMessageEntity m : aiMessageRepository
                .findLiveConversationRowsInWindow(owner, CHAT_ROLE_ASSISTANT, fromInstant, toExclusive)) {
            if (m.getToolCalls() == null || m.getToolCalls().calls() == null
                    || pausedChat.test(m.getCreatedAt())) {
                continue;
            }
            String title = m.getConversation() == null ? null : preview(m.getConversation().getTitle());
            UUID conversationId = m.getConversation() == null ? null : m.getConversation().getId();
            for (ToolCallsEnvelope.ToolCall call : m.getToolCalls().calls()) {
                if (call.name() == null || call.name().isBlank()) {
                    continue;
                }
                out.add(new DetectorInput.ChatToolCallPoint(localDate(m.getCreatedAt()), conversationId,
                        call.name(), title));
            }
        }
        return out;
    }

    /** Per-day means of the day's logged check-in slots; a scale nobody logged stays null. */
    private List<DetectorInput.CheckinDayPoint> toCheckinDays(List<CheckInEntity> checkins) {
        Map<LocalDate, List<CheckInEntity>> byDate = new TreeMap<>();
        for (CheckInEntity c : checkins) {
            byDate.computeIfAbsent(c.getDate(), k -> new ArrayList<>()).add(c);
        }
        List<DetectorInput.CheckinDayPoint> out = new ArrayList<>();
        for (Map.Entry<LocalDate, List<CheckInEntity>> e : byDate.entrySet()) {
            List<CheckInEntity> rows = e.getValue();
            out.add(new DetectorInput.CheckinDayPoint(e.getKey(), rows.size(),
                    mean(rows, CheckInEntity::getEnergy),
                    mean(rows, CheckInEntity::getStress),
                    mean(rows, CheckInEntity::getBody),
                    mean(rows, CheckInEntity::getMental),
                    mean(rows, CheckInEntity::getMood),
                    mean(rows, CheckInEntity::getRested),
                    mean(rows, CheckInEntity::getSoreness),
                    mean(rows, CheckInEntity::getPainIntensity),
                    mean(rows, CheckInEntity::getMotivation),
                    mean(rows, CheckInEntity::getHunger),
                    mean(rows, CheckInEntity::getCraving),
                    mean(rows, CheckInEntity::getDigestion),
                    mean(rows, CheckInEntity::getConnection),
                    mean(rows, CheckInEntity::getDayRating),
                    painRegions(rows)));
        }
        return List.copyOf(out);
    }

    /** The distinct regions any of the day's rows reported, in enum order; empty when none. */
    private static List<PainRegion> painRegions(List<CheckInEntity> rows) {
        java.util.EnumSet<PainRegion> regions = java.util.EnumSet.noneOf(PainRegion.class);
        for (CheckInEntity c : rows) {
            if (c.getPainRegions() != null) {
                for (PainRegion r : c.getPainRegions()) {
                    if (r != null) {
                        regions.add(r);
                    }
                }
            }
        }
        return List.copyOf(regions);
    }

    private static BigDecimal mean(List<CheckInEntity> rows,
                                   java.util.function.Function<CheckInEntity, Integer> field) {
        int sum = 0;
        int n = 0;
        for (CheckInEntity c : rows) {
            Integer v = field.apply(c);
            if (v != null) {
                sum += v;
                n++;
            }
        }
        return n == 0 ? null : BigDecimal.valueOf(sum).divide(BigDecimal.valueOf(n), 2, RoundingMode.HALF_UP);
    }

    /**
     * Per-ROW check-in facts for the slot-behaviour detectors, beside the per-day scale aggregate.
     *
     * <p>{@code writtenAt} comes from {@code createdAt} and NOT from {@code savedAt}:
     * {@code CheckInService.save()} overwrites {@code savedAt} on every upsert, so a check-in
     * edited a week later would look like it was filled a week late. {@code createdAt} is the
     * first write and never moves. A row whose {@code createdAt} is null (legacy) is dropped —
     * absent, not "written at midnight".
     */
    private List<DetectorInput.CheckinSlotPoint> toCheckinSlots(List<CheckInEntity> checkins) {
        List<DetectorInput.CheckinSlotPoint> out = new ArrayList<>();
        for (CheckInEntity c : checkins) {
            if (c.getCreatedAt() == null) {
                continue;
            }
            out.add(new DetectorInput.CheckinSlotPoint(c.getDate(), c.getSlotTime(),
                    c.getCreatedAt().atZone(ZoneId.systemDefault()).toLocalDateTime(),
                    preview(c.getNote()), c.getMotivation(), c.getDigestion()));
        }
        out.sort(Comparator.comparing(DetectorInput.CheckinSlotPoint::date)
                .thenComparing(DetectorInput.CheckinSlotPoint::slotTime));
        return List.copyOf(out);
    }

    /**
     * Local timestamps of the owner's OWN chat messages — the only deterministic proof that a
     * person was using the app at a given wall-clock moment. Push and notification rows prove the
     * SYSTEM acted, not the user, and {@code llm_log_history} moves 1:1 with this anyway.
     * Bounded above by the end of {@code to} so a catch-up run sees no later activity.
     */
    private List<LocalDateTime> gatherUserChatTimes(UUID owner, LocalDate from, LocalDate to) {
        var pausedChatTimes = pausedFrom(owner, from);
        Instant fromInstant = from.atStartOfDay(ZoneId.systemDefault()).toInstant();
        Instant toExclusive = to.plusDays(1).atStartOfDay(ZoneId.systemDefault()).toInstant();
        return aiMessageRepository
                .findByCreatedByAndRoleAndDeletedFalseAndCreatedAtGreaterThanEqualAndCreatedAtLessThanOrderByCreatedAtAsc(
                        owner, CHAT_ROLE_USER, fromInstant, toExclusive)
                .stream()
                .filter(m -> !pausedChatTimes.test(m.getCreatedAt()))
                .map(m -> m.getCreatedAt().atZone(ZoneId.systemDefault()).toLocalDateTime())
                .toList();
    }

    /**
     * Every (the day this record is about, the day it was actually written) pair in the 14-day
     * window, tagged with its genre. Two genres are kept apart deliberately: a workout entered the
     * next morning and a gratitude note backfilled a week later are different behaviours, and one
     * blended ratio would be mush (round-3 spec §5.8).
     *
     * <p>A record whose write timestamp is missing is dropped, and a record written after
     * {@code day} is dropped too — during a catch-up run it had not been written yet.
     */
    private List<DetectorInput.LogLatencyPoint> gatherLogLatencies(UUID owner, LocalDate from,
                                                                   LocalDate to) {
        List<DetectorInput.LogLatencyPoint> out = new ArrayList<>();
        var pausedLatency = pausedFrom(owner, from);

        for (WorkoutSessionEntity s : workoutSessionRepository.findDoneInstancesBetween(owner, from, to)) {
            addLatency(out, GENRE_EVENT, "gym", s.getDate(), s.getCreatedAt(), to);
        }
        for (RunSessionLogEntity r : runSessionLogRepository
                .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, from, to)) {
            addLatency(out, GENRE_EVENT, "futas", r.getDate(), r.getCreatedAt(), to);
        }
        for (SportSessionEntity s : sportSessionRepository
                .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, from, to)) {
            addLatency(out, GENRE_EVENT, "sport", s.getDate(), s.getCreatedAt(), to);
        }
        for (SleepLogEntity s : sleepLogRepository
                .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, from, to)) {
            addLatency(out, GENRE_EVENT, "alvas", s.getDate(), s.getCreatedAt(), to);
        }
        for (WeightLogEntity w : weightLogRepository
                .findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(owner, from)) {
            if (!w.getDate().isAfter(to)) {   // this finder bounds only below
                addLatency(out, GENRE_EVENT, "suly", w.getDate(), w.getCreatedAt(), to);
            }
        }
        for (MealEntity m : mealRepository
                .findByCreatedByAndDeletedFalseAndMealDateBetweenOrderByMealDateAsc(owner, from, to)) {
            addLatency(out, GENRE_EVENT, "etkezes", m.getMealDate(), m.getLoggedAt(), to);
        }

        for (CheckInEntity c : checkInRepository
                .findByCreatedByAndDeletedFalseAndDateBetween(owner, from, to)) {
            addLatency(out, GENRE_REFLECTION, "checkin", c.getDate(), c.getCreatedAt(), to);
        }
        for (JournalEntryEntity j : journalEntryRepository
                .findByCreatedByAndOccurredOnBetweenAndDeletedFalseOrderByOccurredOnDescCreatedAtDesc(
                        owner, from, to)) {
            if (!pausedLatency.test(j.getCreatedAt())) {
                addLatency(out, GENRE_REFLECTION, "naplo", j.getOccurredOn(), j.getCreatedAt(), to);
            }
        }
        for (GratitudeEntryEntity g : gratitudeEntryRepository
                .findByCreatedByAndOccurredOnBetweenAndDeletedFalseOrderByOccurredOnDescCreatedAtDesc(
                        owner, from, to)) {
            if (!pausedLatency.test(g.getCreatedAt())) {
                addLatency(out, GENRE_REFLECTION, "hala", g.getOccurredOn(), g.getCreatedAt(), to);
            }
        }
        for (DecisionEntryEntity d : decisionEntryRepository
                .findByCreatedByAndDecidedOnBetweenAndDeletedFalseOrderByDecidedOnAsc(owner, from, to)) {
            if (!pausedLatency.test(d.getCreatedAt())) {
                addLatency(out, GENRE_REFLECTION, "dontes", d.getDecidedOn(), d.getCreatedAt(), to);
            }
        }
        for (IntentionFocusEntity f : intentionFocusRepository
                .findByCreatedByAndFocusDateBetweenAndDeletedFalseOrderByFocusDateAsc(owner, from, to)) {
            addLatency(out, GENRE_REFLECTION, "fokusz", f.getFocusDate(), f.getCreatedAt(), to);
        }
        return List.copyOf(out);
    }

    private static void addLatency(List<DetectorInput.LogLatencyPoint> out, String genre,
                                   String source, LocalDate aboutDate, Instant writtenAt,
                                   LocalDate upperBound) {
        LocalDate writtenOn = localDate(writtenAt);
        if (writtenOn == null || writtenOn.isAfter(upperBound)) {
            return;
        }
        out.add(new DetectorInput.LogLatencyPoint(genre, source, aboutDate, writtenOn));
    }

    /**
     * The active supplement protocol plus per-day intakes; null when there is no active protocol
     * (absent, never "zero compliance"). The intake finder bounds only BELOW, so the upper bound
     * is applied in memory — the round-1 weight-read precedent for catch-up honesty. Whether an
     * item was EXPECTED on a given day is deliberately NOT decided here: it depends on that day's
     * training, which the detector resolves from {@code trend().gymEightWeeks()} as of two
     * different dates (round-2 spec §4.3). What IS decided here is the item's {@code startedOn} —
     * the one bound the detector cannot derive from the day series alone.
     */
    private DetectorInput.StackContext gatherStack(UUID owner, List<MealEntity> meals, LocalDate from,
                                                   LocalDate to) {
        ProtocolEntity protocol = protocolRepository
                .findByCreatedByAndStatusAndDeletedFalse(owner, "active").orElse(null);
        if (protocol == null) {
            return null;
        }
        Map<UUID, String> names = new HashMap<>();
        for (PantryItemEntity p : pantryItemRepository.findByCreatedByAndDeletedFalseOrderByNameAsc(owner)) {
            names.put(p.getId(), p.getCatalog().getName());
        }
        List<DetectorInput.StackItem> items = new ArrayList<>();
        for (ProtocolItemEntity pi : protocolItemRepository
                .findByProtocolIdAndDeletedFalseOrderByItemOrderAsc(protocol.getId())) {
            // startedOn bounds compliance BELOW: an item added today was never expected last week,
            // so a day before it must not be scored as a skip (spec §4.3 at the item-day level).
            LocalDate startedOn = pi.getCreatedAt() == null ? null
                    : pi.getCreatedAt().atZone(ZoneId.systemDefault()).toLocalDate();
            items.add(new DetectorInput.StackItem(pi.getPantryItemId(),
                    names.getOrDefault(pi.getPantryItemId(), "ismeretlen kiegészítő"),
                    pi.getSlotKey(), pi.getRestDayFallback(), startedOn));
        }

        Map<LocalDate, Set<UUID>> takenByDate = new TreeMap<>();
        for (SupplementIntakeEntity si : supplementIntakeRepository
                .findByCreatedByAndDeletedFalseAndTakenDateGreaterThanEqualOrderByTakenDateAscTakenAtAsc(
                        owner, from)) {
            if (si.getTakenDate().isAfter(to)) {
                continue; // catch-up upper bound (the finder only bounds below)
            }
            takenByDate.computeIfAbsent(si.getTakenDate(), k -> new HashSet<>())
                    .add(si.getPantryItemId());
        }
        // A day exists here only if something was ticked: an unused checklist is unknown, not skipped. On such a
        // day an item eaten as part of a meal (the coffee logged under Étel) counts as taken too.
        for (MealEntity m : meals) {
            Set<UUID> taken = takenByDate.get(m.getMealDate());
            if (taken != null) {
                m.getItems().stream().map(MealItemEntity::getPantryItemId)
                        .filter(java.util.Objects::nonNull).forEach(taken::add);
            }
        }
        List<DetectorInput.StackDayPoint> days = new ArrayList<>();
        for (Map.Entry<LocalDate, Set<UUID>> e : takenByDate.entrySet()) {
            days.add(new DetectorInput.StackDayPoint(e.getKey(), Set.copyOf(e.getValue())));
        }
        return new DetectorInput.StackContext(List.copyOf(items), List.copyOf(days));
    }

    /**
     * The active medication's cycle projected onto every day of the window, reusing
     * {@link MedicationCycleService} rather than reimplementing the cycle-day formula — that
     * formula must have exactly one home. {@code derive} queries the latest dose at-or-before its
     * own date, so it is catch-up-safe by construction.
     *
     * <p>{@code stale} is the round-2 precision guard: {@code derive} CLAMPS a cycle day when the
     * last dose is older than a full cycle (a deliberate Fuel-UI behaviour), which for covariance
     * would pile weeks of no-dose days into the last bucket. The flag lets the detector drop them.
     *
     * <p>Trade-off, mirroring {@link #gatherGymDays}: {@code derive} is called once per window day,
     * so an 8-week window costs ~56 indexed single-row lookups. That is acceptable for a nightly
     * job, and the alternative — reimplementing the cycle-day formula here over one bulk dose read
     * — would give that formula a second home, which is exactly what this method exists to avoid.
     */
    private DetectorInput.MedContext gatherMedCycle(UUID owner, LocalDate from, LocalDate to) {
        MedicationEntity med = medicationRepository
                .findFirstByCreatedByAndActiveTrueAndDeletedFalse(owner).orElse(null);
        if (med == null || med.getCycle() == null) {
            return null;
        }
        int cycleLength = med.getCycle().cycleLengthDays();
        List<DetectorInput.MedCycleDayPoint> days = new ArrayList<>();
        for (LocalDate d = from; !d.isAfter(to); d = d.plusDays(1)) {
            MedicationCycle cycle = medicationCycleService.derive(owner, med, d);
            if (cycle.cycleDay() == 0 || cycle.lastDoseDate() == null) {
                continue; // honest zero: no dose at or before this day
            }
            // cycle.cycleDay() is CLAMPED, so it is NOT a usable days-since-dose once the clamp
            // bites — recompute the true distance. It MUST use the same day authority `derive`
            // used (the dose's administeredDate column), not a local date re-derived from the
            // dose INSTANT in the server zone: those disagree whenever the server zone differs
            // from the offset the dose was logged in, which shifts `stale` by a day and can hide
            // the dose day from DetectorGates.newDoseData (it requires daysSinceDose == 0).
            int daysSince = (int) ChronoUnit.DAYS.between(cycle.lastDoseDate(), d);
            boolean stale = daysSince + 1 > cycleLength;
            days.add(new DetectorInput.MedCycleDayPoint(d, cycle.cycleDay(), cycle.phaseKey(),
                    daysSince, stale));
        }
        return new DetectorInput.MedContext(cycleLength, List.copyOf(days));
    }

    /**
     * Gym instance days in {@code [from, to]}, each with per-exercise aggregates. ONE strategy
     * (implementer's choice per the round-1 brief): for every completed instance, pull ALL its
     * logged sets in one call ({@code findByCreatedByAndWorkoutSessionIdOrderByCreatedAtAsc}) and
     * split working-vs-skipped in memory, rather than the batched working-only finder plus a
     * separate skip count — this keeps the working/skipped bookkeeping in a single pass per
     * instance. The number of gym instances inside an 8-week window is small, so the extra
     * per-instance round trip is acceptable for a nightly job.
     */
    private List<DetectorInput.GymDay> gatherGymDays(UUID owner, LocalDate from, LocalDate to) {
        List<WorkoutSessionEntity> instances = workoutSessionRepository
                .findDoneInstancesBetween(owner, from, to);
        if (instances.isEmpty()) {
            return List.of();
        }
        List<UUID> sessionIds = instances.stream().map(WorkoutSessionEntity::getId).toList();
        Map<UUID, Map<UUID, ExerciseFeedbackEntity>> feedbackBySessionAndExercise = new HashMap<>();
        for (ExerciseFeedbackEntity fb : exerciseFeedbackRepository
                .findByCreatedByAndWorkoutSessionIdIn(owner, sessionIds)) {
            feedbackBySessionAndExercise
                    .computeIfAbsent(fb.getWorkoutSessionId(), k -> new HashMap<>())
                    .put(fb.getExerciseId(), fb);
        }

        List<DetectorInput.GymDay> gymDays = new ArrayList<>();
        for (WorkoutSessionEntity instance : instances) {
            List<ExerciseSetEntity> sets = exerciseSetRepository
                    .findByCreatedByAndWorkoutSessionIdOrderByCreatedAtAsc(owner, instance.getId());
            if (sets.isEmpty()) {
                gymDays.add(new DetectorInput.GymDay(instance.getDate(), List.of(), instance.getType()));
                continue;
            }
            Map<UUID, List<ExerciseSetEntity>> byExercise = new LinkedHashMap<>();
            for (ExerciseSetEntity s : sets) {
                byExercise.computeIfAbsent(s.getExerciseId(), k -> new ArrayList<>()).add(s);
            }
            Map<UUID, String> exerciseNames = exerciseRepository.findAllById(byExercise.keySet())
                    .stream()
                    .filter(e -> owner.equals(e.getCreatedBy()))
                    .collect(java.util.stream.Collectors.toMap(ExerciseEntity::getId, ExerciseEntity::getName));

            Map<UUID, ExerciseFeedbackEntity> feedbackByExercise = feedbackBySessionAndExercise
                    .getOrDefault(instance.getId(), Map.of());

            List<DetectorInput.ExerciseWork> works = new ArrayList<>();
            for (Map.Entry<UUID, List<ExerciseSetEntity>> entry : byExercise.entrySet()) {
                String name = exerciseNames.get(entry.getKey());
                if (name == null) {
                    continue; // not owned (or deleted) — skip rather than surface a stray name
                }
                List<ExerciseSetEntity> all = entry.getValue();
                List<ExerciseSetEntity> working = all.stream()
                        .filter(s -> "working".equals(s.getKind()) && !s.isSkipped())
                        .sorted(Comparator.comparing(ExerciseSetEntity::getSetIndex))
                        .toList();
                int skippedSets = (int) all.stream().filter(ExerciseSetEntity::isSkipped).count();
                List<DetectorInput.SetPoint> setPoints = working.stream()
                        .map(s -> new DetectorInput.SetPoint(s.getSetIndex(), s.getWeightKg(), s.getReps(),
                                s.getRir(), s.getTargetWeightKg(), s.getTargetReps(), s.isSkipped(),
                                s.getTechnique() != null))
                        .toList();
                ExerciseFeedbackEntity fb = feedbackByExercise.get(entry.getKey());
                works.add(new DetectorInput.ExerciseWork(name, working.size(), skippedSets, setPoints,
                        fb != null ? fb.getJointPain() : null,
                        fb != null ? fb.getPump() : null,
                        fb != null ? fb.getWorkload() : null));
            }
            gymDays.add(new DetectorInput.GymDay(instance.getDate(), works, instance.getType()));
        }
        return gymDays;
    }

    private DetectorInput.MesoContext gatherMeso(UUID owner, LocalDate windowStart, LocalDate trendStart,
                                                LocalDate day) {
        List<MesocycleEntity> activeMesos = mesocycleRepository
                .findByCreatedByAndStatusAndDeletedFalse(owner, "active");
        if (activeMesos.isEmpty()) {
            return null;
        }
        MesocycleEntity meso = activeMesos.get(0);
        Set<DayOfWeek> plannedDays = gymScheduleSlotRepository
                .findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(owner)
                .stream()
                .map(slot -> DayOfWeek.of(slot.getDayOfWeek() + 1))
                .collect(java.util.stream.Collectors.toSet());
        Set<LocalDate> doneDays = new HashSet<>(
                workoutSessionRepository.findMesoDoneInstanceDates(owner, windowStart, day));
        // The effective planned dates (B7 K3 final review, like the flags): a session the ledger moved away leaves
        // its day, a moved-in day is planned — so a moved, done session never reads as a missed one. Built over the
        // whole trend window: the motivation detector asks planned(d) for every check-in day back to trendStart, and a
        // date outside the set reads as not planned.
        Set<Integer> slotDows = plannedDays.stream().map(dow -> dow.getValue() - 1)
                .collect(java.util.stream.Collectors.toSet());
        LocalDate plannedFrom = trendStart.isBefore(windowStart) ? trendStart : windowStart;
        Set<LocalDate> plannedDates = EffectivePlanService.plannedGymDates(slotDows, blockDays.active(owner),
                dayAdjustments.effectiveSessions(owner, plannedFrom, day), plannedFrom, day);
        return new DetectorInput.MesoContext(meso.getTitle(), meso.getCurrentWeek(), meso.getWeeks(),
                isDeloadPhase(meso), plannedDays, doneDays, plannedDates);
    }

    /** Mirrors {@code VolumeProgressionService.isDeloadPhase}: phaseCurve[currentWeek-1], bounds-checked. */
    private boolean isDeloadPhase(MesocycleEntity meso) {
        List<String> phaseCurve = meso.getPhaseCurve();
        int idx = meso.getCurrentWeek() - 1;
        if (phaseCurve == null || idx < 0 || idx >= phaseCurve.size()) {
            return false;
        }
        return PHASE_DELOAD.equalsIgnoreCase(phaseCurve.get(idx));
    }

    private DetectorInput.SportPoint toSportPoint(SportSessionEntity s) {
        return new DetectorInput.SportPoint(
                s.getDate(), s.getSport(), s.getRpe(), s.getShoulderStrain(), s.getJumpCount(), s.getIntensity());
    }

    private DetectorInput.RunPoint toRunPoint(RunSessionLogEntity r) {
        return new DetectorInput.RunPoint(
                r.getDate(), r.getRpeActual(), r.getHrRecoverySec(), r.getCompletedRounds());
    }

    private DetectorInput.SleepPoint toSleepPoint(SleepLogEntity s) {
        return new DetectorInput.SleepPoint(s.getDate(), s.getQuality(), s.getDurationH(), s.getAwakenings(),
                parseClock(s.getBedtime()), parseClock(s.getWakeup()));
    }

    /** "HH:mm" → LocalTime; null (never a default) when absent or malformed. */
    private static LocalTime parseClock(String hhmm) {
        if (hhmm == null || hhmm.isBlank()) {
            return null;
        }
        try {
            return LocalTime.parse(hhmm.strip());
        } catch (java.time.format.DateTimeParseException e) {
            return null;
        }
    }

    /**
     * One meal-aggregate row per day that has at least one logged meal. Macros are what was eaten: the frozen item
     * snapshots at the logged amount, as on every page (mezo-r36n9.585). The NOVA-4 share is kcal-weighted over the
     * LINE level ({@code MealItemEntity.snapshotNova}) rather than the meal-level {@code breakdown.nova}
     * envelope, because {@code breakdown} can be NULL on legacy/manual meals while the line
     * snapshots are written for every line (round-2 spec §4.1). Targets mirror
     * {@code FuelDayService} exactly: kcal is the SERVED target ({@link #kcalTarget}, via
     * {@link DayTargetProjector}), protein the active goal's week segment, else the config.
     */
    private List<DetectorInput.MealDayPoint> gatherMealDays(UUID owner, List<MealEntity> meals, LocalDate from,
                                                           LocalDate to) {
        if (meals.isEmpty()) {
            return List.of();
        }
        GoalEntity goal = goalRepository.findByCreatedByAndStatusAndDeletedFalse(owner, "active")
                .stream().findFirst().orElse(null);
        // No goal → the owner's OWN maintenance targets, never the static mezo.nutrition (mezo-r36n9.312).
        NutritionTargetsProperties fallback = goal == null ? personalFallback.forUser(owner) : nutritionTargets;
        // ONE batched movement read for the whole window (mezo-32m82), only when a goal can use it —
        // per-date movementOn over 8 trend weeks would be ~56 query sets.
        Map<LocalDate, WorkoutWindowQueryService.DayMovement> movement = goal == null ? Map.of()
                : workoutWindowQueryService.movementBetween(owner, from, to);

        // Kihagyás S3: a kímélő-mód day is not judged against a kcal target. GUIDANCE (illness,
        // stomach) and ESTIMATE (travel) days leave the adherence rows entirely; a MAINTENANCE
        // (injury) day stays, against a target without the goal deficit.
        Map<LocalDate, RecoveryFuelMode> fuelModes = new HashMap<>();
        recoveryPeriodService.fuelDays(owner, from, to)
                .forEach((d, p) -> fuelModes.put(d, RecoveryFuelMode.of(p.getCategory())));

        Map<LocalDate, List<MealEntity>> byDate = new LinkedHashMap<>();
        for (MealEntity m : meals) {
            RecoveryFuelMode mode = fuelModes.get(m.getMealDate());
            if (mode != null && mode.unjudged()) {
                continue;
            }
            byDate.computeIfAbsent(m.getMealDate(), k -> new ArrayList<>()).add(m);
        }
        List<DetectorInput.MealDayPoint> out = new ArrayList<>();
        for (Map.Entry<LocalDate, List<MealEntity>> e : byDate.entrySet()) {
            LocalDate date = e.getKey();
            BigDecimal kcal = BigDecimal.ZERO;
            BigDecimal protein = BigDecimal.ZERO;
            BigDecimal carbs = BigDecimal.ZERO;
            BigDecimal fat = BigDecimal.ZERO;
            BigDecimal classifiedKcal = BigDecimal.ZERO;
            BigDecimal nova4Kcal = BigDecimal.ZERO;
            List<DetectorInput.MealPoint> mealPoints = new ArrayList<>();
            for (MealEntity m : e.getValue()) {
                BigDecimal mealKcal = BigDecimal.ZERO;
                Integer dominantNova = null;
                java.util.LinkedHashSet<String> itemNames = new java.util.LinkedHashSet<>();
                BigDecimal dominantKcal = BigDecimal.ZERO;
                for (MealItemEntity item : m.getItems()) {
                    Macros eaten = mealMapper.contribution(item);
                    BigDecimal lineKcal = eaten.getKcal();
                    mealKcal = mealKcal.add(lineKcal);
                    if (item.getSnapshotName() != null && !item.getSnapshotName().isBlank()) {
                        itemNames.add(item.getSnapshotName().strip().toLowerCase(java.util.Locale.ROOT));
                    }
                    protein = protein.add(eaten.getP());
                    carbs = carbs.add(eaten.getC());
                    fat = fat.add(eaten.getF());
                    if (item.getSnapshotNova() != null) {
                        classifiedKcal = classifiedKcal.add(lineKcal);
                        if (item.getSnapshotNova() >= 4) {
                            nova4Kcal = nova4Kcal.add(lineKcal);
                        }
                        if (lineKcal.compareTo(dominantKcal) > 0) {
                            dominantKcal = lineKcal;
                            dominantNova = item.getSnapshotNova().intValue();
                        }
                    }
                }
                kcal = kcal.add(mealKcal);
                mealPoints.add(new DetectorInput.MealPoint(
                        m.getSlot(),
                        LocalTime.from(m.getLoggedAt().atZone(ZoneId.systemDefault())),
                        mealKcal, dominantNova, List.copyOf(itemNames)));
            }
            BigDecimal coverage = kcal.signum() == 0 ? null
                    : classifiedKcal.divide(kcal, 4, RoundingMode.HALF_UP);
            BigDecimal nova4Share = classifiedKcal.signum() == 0 ? null
                    : nova4Kcal.divide(classifiedKcal, 4, RoundingMode.HALF_UP);
            out.add(new DetectorInput.MealDayPoint(date, kcal, protein, carbs, fat,
                    nova4Share, coverage,
                    kcalTarget(goal, date, movement, fuelModes.get(date) == RecoveryFuelMode.MAINTENANCE, fallback),
                    proteinTarget(goal, date, fallback),
                    List.copyOf(mealPoints)));
        }
        return List.copyOf(out);
    }

    /**
     * The date's SERVED kcal target, projected through the same {@link DayTargetProjector}
     * {@code FuelDayService} uses (mezo-32m82, mezo-tb3s2) — goal-week segment, base + logged
     * planned + extra movement + balance, BMR floor — so the adherence detectors judge a day
     * against exactly the number the Fuel hero showed. No goal → the config kcal. {@code movement}
     * is the window's batched {@link WorkoutWindowQueryService#movementBetween} read.
     */
    private BigDecimal kcalTarget(GoalEntity goal, LocalDate date,
            Map<LocalDate, WorkoutWindowQueryService.DayMovement> movement, boolean dropDeficit,
            NutritionTargetsProperties fallback) {
        if (goal == null) {
            return BigDecimal.valueOf(fallback.kcal());
        }
        return BigDecimal.valueOf(DayTargetProjector.project(
            segmentFor(goal, date),
            EnergyBase.of(goal.getTdeeBootstrap()),
            () -> movement.getOrDefault(date, WorkoutWindowQueryService.DayMovement.NONE),
            nutritionTargets, dropDeficit).kcal());
    }

    /** {@code FuelDayService#targetSet} precedence: goal-week segment protein, else config. */
    private BigDecimal proteinTarget(GoalEntity goal, LocalDate date, NutritionTargetsProperties fallback) {
        GoalPrescriptionJson.Segment seg = segmentFor(goal, date);
        return BigDecimal.valueOf(seg != null && seg.proteinG() != null ? seg.proteinG() : fallback.p());
    }

    private GoalPrescriptionJson.Segment segmentFor(GoalEntity goal, LocalDate date) {
        if (goal == null || goal.getStartDate() == null) {
            return null;
        }
        long week = ChronoUnit.DAYS.between(goal.getStartDate(), date) / 7 + 1;
        return GoalPrescriptionJson.currentSegment(goal.getPrescription(), week);
    }

    /** Per-day water totals; a day with no log is ABSENT, never a 0 ml row. */
    private List<DetectorInput.WaterDayPoint> gatherWaterDays(UUID owner, LocalDate from, LocalDate to) {
        List<DetectorInput.WaterDayPoint> out = new ArrayList<>();
        for (Object[] row : waterLogRepository.sumsBetween(owner, from, to)) {
            out.add(new DetectorInput.WaterDayPoint((LocalDate) row[0],
                    ((Number) row[1]).intValue(), nutritionTargets.water()));
        }
        return List.copyOf(out);
    }

    /**
     * One row per day on which the user either set a focus or closed the day — a day with neither
     * is absent, not a zero row. {@code reflection} stays null when the morning happened but the
     * evening did not; that asymmetry IS the promise-vs-delivery signal, so it must survive here.
     */
    private List<DetectorInput.IntentionDayPoint> gatherIntentionDays(UUID owner, LocalDate from,
                                                                      LocalDate to) {
        Map<LocalDate, Integer> focusCounts = new TreeMap<>();
        for (IntentionFocusEntity f : intentionFocusRepository
                .findByCreatedByAndFocusDateBetweenAndDeletedFalseOrderByFocusDateAsc(owner, from, to)) {
            LocalDate writtenOn = localDate(f.getCreatedAt());
            if (writtenOn != null && writtenOn.isAfter(to)) {
                continue;
            }
            focusCounts.merge(f.getFocusDate(), 1, Integer::sum);
        }
        Map<LocalDate, String> reflections = new TreeMap<>();
        for (DailyIntentionEntity d : dailyIntentionRepository
                .findByCreatedByAndIntentionDateBetweenAndDeletedFalseOrderByIntentionDateAsc(
                        owner, from, to)) {
            LocalDate writtenOn = localDate(d.getCreatedAt());
            if (writtenOn != null && writtenOn.isAfter(to)) {
                continue;
            }
            reflections.put(d.getIntentionDate(), d.getReflection());
        }
        Set<LocalDate> dates = new java.util.TreeSet<>(focusCounts.keySet());
        dates.addAll(reflections.keySet());
        List<DetectorInput.IntentionDayPoint> out = new ArrayList<>();
        for (LocalDate d : dates) {
            out.add(new DetectorInput.IntentionDayPoint(d, focusCounts.getOrDefault(d, 0),
                    reflections.get(d)));
        }
        return List.copyOf(out);
    }

    /**
     * Every decision the owner has, bounded above by {@code day}. The whole history is read rather
     * than a window because {@code decision-review-backlog} asks "what is still unreviewed as of
     * day" — an entry decided months ago can be the backlog. Catch-up honesty is applied on BOTH
     * timestamps: an entry written after {@code day} did not exist yet, and a review performed
     * after {@code day} had not happened yet, so it is carried as still-unreviewed.
     */
    private List<DetectorInput.DecisionPoint> gatherDecisions(UUID owner, LocalDate day) {
        List<DetectorInput.DecisionPoint> out = new ArrayList<>();
        var pausedDecisions = learningPause.pausedPredicate(owner,
                java.time.Instant.EPOCH, Instant.now().plusSeconds(60));
        for (DecisionEntryEntity e : decisionEntryRepository
                .findByCreatedByAndDeletedFalseOrderByDecidedOnDescCreatedAtDesc(owner)) {
            LocalDate writtenOn = localDate(e.getCreatedAt());
            if (writtenOn == null || writtenOn.isAfter(day) || pausedDecisions.test(e.getCreatedAt())
                    || learningPause.isTainted("decision_entry", e.getId())) {
                continue;
            }
            LocalDate reviewedOn = localDate(e.getReviewedAt());
            Short rating = e.getOutcomeRating();
            if (reviewedOn != null && reviewedOn.isAfter(day)) {
                reviewedOn = null;   // not yet reviewed AS OF day
                rating = null;
            }
            out.add(new DetectorInput.DecisionPoint(e.getDecidedOn(), writtenOn, e.getReviewDue(),
                    reviewedOn, rating, preview(e.getDecisionText())));
        }
        return List.copyOf(out);
    }

    /** mezo-rrjxe ("Most ne tanulj"): text written inside a pause is invisible to every detector. */
    private java.util.function.Predicate<Instant> pausedFrom(UUID owner, LocalDate from) {
        return learningPause.pausedPredicate(owner, from.minusDays(1).atStartOfDay(ZoneId.systemDefault()).toInstant(),
                Instant.now().plusSeconds(60));
    }

    private List<DetectorInput.GratitudePoint> gatherGratitudes(UUID owner, LocalDate from,
                                                                LocalDate to) {
        List<DetectorInput.GratitudePoint> out = new ArrayList<>();
        var pausedGratitude = pausedFrom(owner, from);
        for (GratitudeEntryEntity e : gratitudeEntryRepository
                .findByCreatedByAndOccurredOnBetweenAndDeletedFalseOrderByOccurredOnDescCreatedAtDesc(
                        owner, from, to)) {
            LocalDate writtenOn = localDate(e.getCreatedAt());
            if (writtenOn != null && writtenOn.isAfter(to) || pausedGratitude.test(e.getCreatedAt())
                    || learningPause.isTainted("gratitude_entry", e.getId())) {
                continue;
            }
            out.add(new DetectorInput.GratitudePoint(e.getOccurredOn(), writtenOn, e.getLifeArea()));
        }
        return List.copyOf(out);
    }

    /**
     * The Életjel day series; null when the owner has never closed a day (absent, not "all zero").
     * The green threshold travels with the series because a detector may not read configuration.
     */
    private DetectorInput.NeedsContext gatherNeeds(UUID owner, LocalDate from, LocalDate to) {
        List<NeedsDayEntity> rows = needsDayRepository
                .findByCreatedByAndNeedsDateBetweenAndDeletedFalseOrderByNeedsDateAsc(owner, from, to)
                .stream()
                .filter(r -> {
                    LocalDate writtenOn = localDate(r.getCreatedAt());
                    return writtenOn == null || !writtenOn.isAfter(to);
                })
                .toList();
        if (rows.isEmpty()) {
            return null;
        }
        List<DetectorInput.NeedsDayPoint> days = rows.stream()
                .map(r -> new DetectorInput.NeedsDayPoint(r.getNeedsDate(), r.getEnergia(),
                        r.getHidratacio(), r.getPihenes(), r.getMozgas(), r.getLelek(), r.getRend(),
                        r.getGreenCount(), r.isAllGreen(), r.getStreakDays()))
                .toList();
        return new DetectorInput.NeedsContext(needsProperties.greenThreshold(), days);
    }

    /** {@code Instant} → local date in the JVM default zone, the read layer's one convention. */
    private static LocalDate localDate(java.time.Instant at) {
        return at == null ? null : at.atZone(ZoneId.systemDefault()).toLocalDate();
    }

    /** Raw text truncated for EVIDENCE only. Never parsed, never interpreted (spec §4.4). */
    private static String preview(String text) {
        if (text == null || text.isBlank()) {
            return null;
        }
        String trimmed = text.strip();
        return trimmed.length() <= EVIDENCE_CHARS ? trimmed
                : trimmed.substring(0, EVIDENCE_CHARS).strip() + "…";
    }
}
