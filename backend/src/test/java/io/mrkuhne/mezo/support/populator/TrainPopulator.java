package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.train.entity.ExerciseCatalogEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseFeedbackEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.GymScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.MuscleGroupVolumeLogEntity;
import io.mrkuhne.mezo.feature.train.entity.ProvenanceEnvelope;
import io.mrkuhne.mezo.feature.train.entity.SportEventEntity;
import io.mrkuhne.mezo.feature.train.entity.SportScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.VolumeRecomputeJson;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseFeedbackRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.GymScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.MuscleGroupVolumeLogRepository;
import io.mrkuhne.mezo.feature.train.repository.SportEventRepository;
import io.mrkuhne.mezo.feature.train.repository.SportScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;
import org.springframework.transaction.annotation.Transactional;

/**
 * Test data factory for the Train aggregate (mesocycle + per-muscle volume log) — see
 * docs/references/integration_test_framework.md (one populator per aggregate). Persists via
 * repository {@code saveAndFlush} so DB constraints fire.
 */
@TestComponent
@RequiredArgsConstructor
public class TrainPopulator {

    private final MesocycleRepository mesocycleRepository;
    private final ExerciseCatalogRepository exerciseCatalogRepository;
    private final MuscleGroupVolumeLogRepository volumeLogRepository;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final ExerciseRepository exerciseRepository;
    private final ExerciseSetRepository exerciseSetRepository;
    private final ExerciseFeedbackRepository exerciseFeedbackRepository;
    private final GymScheduleSlotRepository gymScheduleSlotRepository;
    private final SportSessionRepository sportSessionRepository;
    private final SportScheduleSlotRepository sportScheduleSlotRepository;
    private final SportEventRepository sportEventRepository;

    /** JPA-managed shared EntityManager — {@code created_at} backdates need a native update since
     *  {@code OwnedEntity.createdAt} is {@code @CreationTimestamp}-generated on insert
     *  ({@code FlagLogPopulator.raiseAt} precedent); field-injected {@code @PersistenceContext} is
     *  the house exception to constructor DI (see {@code ResetDatabase}). */
    @PersistenceContext
    private EntityManager em;

    /** A user-authored catalog exercise (created_by set) for catalog-write tests. */
    public ExerciseCatalogEntity createUserCatalogExercise(UUID createdBy, String name, String muscle, String type) {
        ExerciseCatalogEntity e = new ExerciseCatalogEntity();
        e.setCreatedBy(createdBy);
        e.setSlug(name.toLowerCase().replaceAll("[^a-z0-9]+", "-") + "-" + java.util.UUID.randomUUID());
        e.setName(name);
        e.setMuscle(muscle);
        e.setType(type);
        e.setStim(new java.math.BigDecimal("0.60"));
        e.setFatigue(new java.math.BigDecimal("0.30"));
        return exerciseCatalogRepository.saveAndFlush(e);
    }

    public MesocycleEntity createMesocycle(UUID createdBy, String title, String status) {
        MesocycleEntity m = new MesocycleEntity();
        m.setVolumeModel((short) 2); // fixtures exercise the amount model; migration tests flip a run back to 1
        m.setCreatedBy(createdBy);
        m.setTitle(title);
        m.setShortTitle(title);
        m.setStatus(status);
        m.setStartDate(LocalDate.parse("2026-05-01"));
        m.setEndDate(LocalDate.parse("2026-06-12"));
        m.setWeeks(6);
        m.setCurrentWeek(3);
        m.setSplit("Pull / Push / Legs · 5×/hét");
        m.setStyle("RP · 6 hét");
        m.setPhaseCurve(List.of("MEV", "MAV", "Deload"));
        m.setVolumeRecompute(new VolumeRecomputeJson("Vasárnap", "Vasárnap", "batch",
            List.of(new VolumeRecomputeJson.Change("back", "MRV +2", "stabil", null))));
        return saveRun(m);
    }

    /**
     * Meso with a uniform single-phase curve of length {@code weeks} — keeps the projection's
     * segmentation driven solely by running on/off (no meso-phase boundaries), so the worked TDEE
     * step numbers stay clean.
     */
    public MesocycleEntity createMesocycleWithPhase(
        UUID createdBy, String title, String status, int weeks, String phase) {
        MesocycleEntity m = new MesocycleEntity();
        m.setVolumeModel((short) 2); // fixtures exercise the amount model; migration tests flip a run back to 1
        m.setCreatedBy(createdBy);
        m.setTitle(title);
        m.setShortTitle(title);
        m.setStatus(status);
        m.setStartDate(LocalDate.parse("2026-06-01"));
        m.setEndDate(LocalDate.parse("2026-06-01").plusWeeks(weeks).minusDays(1));
        m.setWeeks(weeks);
        m.setCurrentWeek(1);
        m.setSplit("Pull / Push / Legs · 5×/hét");
        m.setStyle("RP · " + weeks + " hét");
        List<String> curve = new java.util.ArrayList<>();
        for (int i = 0; i < weeks; i++) {
            curve.add(phase);
        }
        m.setPhaseCurve(curve);
        m.setVolumeRecompute(new VolumeRecomputeJson("Vasárnap", "Vasárnap", "batch",
            List.of(new VolumeRecomputeJson.Change("back", "MRV +2", "stabil", null))));
        return saveRun(m);
    }

    /**
     * One current (active or paused) run per user — {@code ux_mesocycle_one_current}, mezo-r36n9.288.28. A fixture
     * that makes a second current run closes the earlier one first, as activating a run does in the product.
     */
    private MesocycleEntity saveRun(MesocycleEntity m) {
        if ("active".equals(m.getStatus()) || "paused".equals(m.getStatus())) {
            mesocycleRepository.findCurrent(m.getCreatedBy())
                .filter(prev -> !prev.getId().equals(m.getId()))
                .ifPresent(prev -> {
                prev.setStatus("archived");
                mesocycleRepository.saveAndFlush(prev);
            });
        }
        return mesocycleRepository.saveAndFlush(m);
    }

    public MuscleGroupVolumeLogEntity createVolumeLog(UUID createdBy, UUID mesocycleId, String muscle) {
        return createVolumeLog(createdBy, mesocycleId, muscle, 14);
    }

    /** Volume log with an explicit prescribed weekly hard-set count (muscle-guard tests). */
    public MuscleGroupVolumeLogEntity createVolumeLog(
        UUID createdBy, UUID mesocycleId, String muscle, int currentSets) {
        MuscleGroupVolumeLogEntity v = new MuscleGroupVolumeLogEntity();
        v.setCreatedBy(createdBy);
        v.setMesocycleId(mesocycleId);
        v.setMuscle(muscle);
        v.setMev(8);
        v.setMav(14);
        v.setMrv(20);
        v.setCurrentSets(currentSets);
        v.setSource(new ProvenanceEnvelope(
            new ProvenanceEnvelope.Baseline("RP guidelines · intermediate", 8, 12, 18),
            List.of(new ProvenanceEnvelope.Adjustment("pattern", "test", Map.of("mrv", 2), null)),
            0.78, null, null));
        return volumeLogRepository.saveAndFlush(v);
    }

    /**
     * Volume log whose provenance envelope carries NO baseline — the pre-provenance shape a legacy
     * run can still have on disk (the rerun materialization must not turn that into a null
     * {@code VolumeBaseline.name}).
     */
    public MuscleGroupVolumeLogEntity createVolumeLogWithoutBaseline(
        UUID createdBy, UUID mesocycleId, String muscle) {
        MuscleGroupVolumeLogEntity v = createVolumeLog(createdBy, mesocycleId, muscle);
        v.setSource(new ProvenanceEnvelope(null, List.of(), 0.5, null, null));
        return volumeLogRepository.saveAndFlush(v);
    }

    public WorkoutSessionEntity createWorkoutSession(UUID createdBy, UUID mesocycleId,
        String dayLabel, String type, int orderIndex, String status) {
        return createWorkoutSession(createdBy, mesocycleId, dayLabel, type, orderIndex, status, false);
    }

    public WorkoutSessionEntity createWorkoutSession(UUID createdBy, UUID mesocycleId,
        String dayLabel, String type, int orderIndex, String status, boolean muscleAccent) {
        WorkoutSessionEntity s = new WorkoutSessionEntity();
        s.setCreatedBy(createdBy);
        s.setMesocycleId(mesocycleId);
        s.setDayLabel(dayLabel);
        s.setType(type);
        s.setMuscle("hát");
        s.setMuscleAccent(muscleAccent);
        s.setOrderIndex(orderIndex);
        s.setStatus(status);
        return workoutSessionRepository.saveAndFlush(s);
    }

    /** An active mesocycle — high-level scenario builder for the prescribed-sets round-trip. */
    public MesocycleEntity createActiveMeso(UUID createdBy) {
        return createMesocycle(createdBy, "P1 meso", "active");
    }

    /**
     * An active mesocycle whose {@code startDate} sits {@code weeksAgo} full weeks in the past —
     * the volume-rollover trigger's scenario builder (calendar week now sits ahead of week 1).
     * {@code volumeRecompute} starts {@code null} (never recomputed), {@code currentWeek} at 1.
     */
    public MesocycleEntity activeMesoStartedWeeksAgo(
        UUID createdBy, int weeksAgo, int weeks, List<String> phaseCurve) {
        return saveRun(runStartedWeeksAgo(createdBy, weeksAgo, weeks, phaseCurve));
    }

    private MesocycleEntity runStartedWeeksAgo(
        UUID createdBy, int weeksAgo, int weeks, List<String> phaseCurve) {
        MesocycleEntity m = new MesocycleEntity();
        m.setVolumeModel((short) 2); // fixtures exercise the amount model; migration tests flip a run back to 1
        m.setCreatedBy(createdBy);
        m.setTitle("Volume rollover meso");
        m.setShortTitle("Volume rollover meso");
        m.setStatus("active");
        LocalDate start = LocalDate.now().minusWeeks(weeksAgo);
        m.setStartDate(start);
        m.setEndDate(start.plusWeeks(weeks).minusDays(1));
        m.setWeeks(weeks);
        m.setCurrentWeek(1);
        m.setSplit("Pull / Push / Legs · 5×/hét");
        m.setStyle("RP · " + weeks + " hét");
        m.setPhaseCurve(phaseCurve);
        m.setVolumeRecompute(null);
        return m;
    }

    /**
     * {@link #activeMesoStartedWeeksAgo} with an explicit {@code currentWeek}, which on a real run
     * only advances on the weekly volume rollover and can therefore lag the calendar. Lets a test
     * pin the run's stored progress INDEPENDENTLY of its dates — both the up-to-date case and the
     * deliberately STALE one (the close report must freeze an arc consistent with adherence either
     * way, mezo-meyc.2).
     */
    public MesocycleEntity activeMesoStartedWeeksAgo(
        UUID createdBy, int weeksAgo, int weeks, int currentWeek, List<String> phaseCurve) {
        MesocycleEntity m = runStartedWeeksAgo(createdBy, weeksAgo, weeks, phaseCurve);
        m.setCurrentWeek(currentWeek);
        return saveRun(m);
    }

    /**
     * An ARCHIVED run with NO {@code closedAt} — the legacy backfill fixture (mezo-meyc.2): the
     * shape every run archived before the close-report feature (or auto-archived by starting the
     * next one) has on disk. {@code endDate} deliberately stays AHEAD of today, so a report window
     * that fell back to "now" instead of {@code endDate} would produce different numbers.
     */
    public MesocycleEntity legacyArchivedMesoStartedWeeksAgo(
        UUID createdBy, int weeksAgo, int weeks, List<String> phaseCurve) {
        MesocycleEntity m = runStartedWeeksAgo(createdBy, weeksAgo, weeks, phaseCurve);
        m.setStatus("archived");
        m.setCurrentWeek(weeks);
        m.setClosedAt(null);
        return saveRun(m);
    }

    /** A template day (templateSessionId null) hanging off a meso — logSet's exercise chain root. */
    public WorkoutSessionEntity createTemplateDay(UUID createdBy, UUID mesocycleId, String dayLabel) {
        return createWorkoutSession(createdBy, mesocycleId, dayLabel, "gym", 0, "active");
    }

    /** Start an active instance from a template day (copies the day fields, links templateSessionId). */
    public WorkoutSessionEntity startInstance(UUID createdBy, UUID templateDayId) {
        WorkoutSessionEntity template = workoutSessionRepository.findById(templateDayId).orElseThrow();
        return createWorkoutInstance(createdBy, template, LocalDate.now(), "active");
    }

    public ExerciseEntity createExercise(UUID createdBy, UUID workoutSessionId, String name,
        int orderIndex) {
        ExerciseEntity e = new ExerciseEntity();
        e.setCreatedBy(createdBy);
        e.setWorkoutSessionId(workoutSessionId);
        e.setName(name);
        e.setMuscle("hát");
        e.setWarmupSets(2);
        e.setWorkingSets(3);
        e.setRepMin(6);
        e.setRepMax(8);
        e.setTargetRir(1);
        e.setType("compound");
        e.setOrderIndex(orderIndex);
        return exerciseRepository.saveAndFlush(e);
    }

    /** Recipe-shaped exercise with explicit muscle/type (P1 prescribed-sets round-trip tests). */
    public ExerciseEntity createExercise(UUID createdBy, UUID workoutSessionId, String name,
        String muscle, String type) {
        ExerciseEntity e = new ExerciseEntity();
        e.setCreatedBy(createdBy);
        e.setWorkoutSessionId(workoutSessionId);
        e.setName(name);
        e.setMuscle(muscle);
        e.setWarmupSets(2);
        e.setWorkingSets(3);
        e.setRepMin(6);
        e.setRepMax(8);
        e.setTargetRir(0);
        e.setType(type);
        e.setOrderIndex(0);
        return exerciseRepository.saveAndFlush(e);
    }

    /** Catalog-linked exercise with explicit muscle/type — record-aggregation tests. */
    public ExerciseEntity createExercise(UUID createdBy, UUID workoutSessionId, String name,
        int orderIndex, String muscle, String type, UUID catalogId) {
        ExerciseEntity e = new ExerciseEntity();
        e.setCreatedBy(createdBy);
        e.setWorkoutSessionId(workoutSessionId);
        e.setName(name);
        e.setMuscle(muscle);
        e.setWarmupSets(2);
        e.setWorkingSets(3);
        e.setRepMin(6);
        e.setRepMax(8);
        e.setTargetRir(1);
        e.setType(type);
        e.setCatalogId(catalogId);
        e.setOrderIndex(orderIndex);
        return exerciseRepository.saveAndFlush(e);
    }

    /** Logged set with explicit doneAt (record date/ordering tests); weightKg null = bodyweight. */
    public ExerciseSetEntity createLoggedSet(UUID createdBy, UUID exerciseId, UUID workoutSessionId,
        int setIndex, String weightKg, int reps, int rir, Instant doneAt) {
        ExerciseSetEntity set = new ExerciseSetEntity();
        set.setCreatedBy(createdBy);
        set.setExerciseId(exerciseId);
        set.setWorkoutSessionId(workoutSessionId);
        set.setSetIndex(setIndex);
        set.setWeightKg(weightKg != null ? new BigDecimal(weightKg) : null);
        set.setReps(reps);
        set.setRir(rir);
        set.setDoneAt(doneAt);
        return exerciseSetRepository.saveAndFlush(set);
    }

    /**
     * Logged set carrying the Progresszió-prescribed target snapshotted onto the row at log time
     * (mezo-wp6n) — the TARGET_HIT medal fixture. Pass a null {@code targetWeightKg} /
     * {@code targetReps} for the unprescribed arm.
     */
    public ExerciseSetEntity createTargetedSet(UUID createdBy, UUID exerciseId, UUID workoutSessionId,
        int setIndex, String weightKg, int reps, String targetWeightKg, Integer targetReps, Instant doneAt) {
        ExerciseSetEntity set = createLoggedSet(
            createdBy, exerciseId, workoutSessionId, setIndex, weightKg, reps, 1, doneAt);
        set.setTargetWeightKg(targetWeightKg != null ? new BigDecimal(targetWeightKg) : null);
        set.setTargetReps(targetReps);
        return exerciseSetRepository.saveAndFlush(set);
    }

    /** Fully-specified set (explicit weight/reps/skip) — GymSignal aggregation tests. */
    public ExerciseSetEntity createExerciseSetFull(UUID createdBy, UUID exerciseId,
        UUID workoutSessionId, int setIndex, BigDecimal weightKg, Integer reps, boolean skipped) {
        ExerciseSetEntity s = new ExerciseSetEntity();
        s.setCreatedBy(createdBy);
        s.setExerciseId(exerciseId);
        s.setWorkoutSessionId(workoutSessionId);
        s.setSetIndex(setIndex);
        s.setWeightKg(weightKg);
        s.setReps(reps);
        s.setSkipped(skipped);
        return exerciseSetRepository.saveAndFlush(s);
    }

    public ExerciseSetEntity createExerciseSet(UUID createdBy, UUID exerciseId, int setIndex) {
        ExerciseSetEntity set = new ExerciseSetEntity();
        set.setCreatedBy(createdBy);
        set.setExerciseId(exerciseId);
        set.setSetIndex(setIndex);
        set.setWeightKg(new BigDecimal("82.50"));
        set.setReps(8);
        set.setRir(1);
        return exerciseSetRepository.saveAndFlush(set);
    }

    /** Persist a hand-built session row — e.g. a custom (saját) template, which has no mesocycle. */
    public WorkoutSessionEntity save(WorkoutSessionEntity session) {
        return workoutSessionRepository.saveAndFlush(session);
    }

    /** Instance row: copies the template's day fields, links back via templateSessionId. */
    public WorkoutSessionEntity createWorkoutInstance(UUID createdBy, WorkoutSessionEntity template,
        LocalDate date, String status) {
        return createWorkoutInstance(createdBy, template, date, status, (String) null);
    }

    /**
     * Instance row carrying a workout-level CLOSING note (mezo-d20.13) — deliberately
     * {@code closingNote}, not {@code note}: the latter is the template day's plan note, on a
     * different row of the same table. Copies {@code origin} from the template, matching
     * {@code WorkoutService#startInstance}'s real write (mezo-32m82 movementOn needs a
     * custom-origin instance to read as EXTRA, not planned).
     */
    public WorkoutSessionEntity createWorkoutInstance(UUID createdBy, WorkoutSessionEntity template,
        LocalDate date, String status, String closingNote) {
        WorkoutSessionEntity s = new WorkoutSessionEntity();
        s.setClosingNote(closingNote);
        s.setCreatedBy(createdBy);
        s.setMesocycleId(template.getMesocycleId());
        s.setOrigin(template.getOrigin());
        s.setTemplateSessionId(template.getId());
        s.setDayLabel(template.getDayLabel());
        s.setType(template.getType());
        s.setMuscle(template.getMuscle());
        s.setMuscleAccent(template.isMuscleAccent());
        s.setOrderIndex(template.getOrderIndex());
        s.setDate(date);
        s.setStatus(status);
        return workoutSessionRepository.saveAndFlush(s);
    }

    /** Instance row carrying an explicit {@code activeSeconds} — the movementOn extra-gym-kcal
     *  fixture (mezo-32m82): the net kcal estimate is driven by the derived work time. */
    public WorkoutSessionEntity createWorkoutInstance(UUID createdBy, WorkoutSessionEntity template,
        LocalDate date, String status, Integer activeSeconds) {
        WorkoutSessionEntity s = createWorkoutInstance(createdBy, template, date, status);
        s.setActiveSeconds(activeSeconds);
        return workoutSessionRepository.saveAndFlush(s);
    }

    /** A CUSTOM (saját) template day (origin='custom') — {@link #createWorkoutInstance} copies
     *  this onto its instances, so a completed instance of it reads as movementOn EXTRA, never
     *  planned (mezo-32m82). */
    public WorkoutSessionEntity createCustomTemplateDay(UUID createdBy, String dayLabel) {
        WorkoutSessionEntity s = new WorkoutSessionEntity();
        s.setCreatedBy(createdBy);
        s.setDayLabel(dayLabel);
        s.setType("gym");
        s.setMuscle("teljes test");
        s.setStatus("active");
        s.setOrigin("custom");
        return workoutSessionRepository.saveAndFlush(s);
    }

    /** Overwrites a persisted sport session's {@code kcal} (net activity-energy value) — the
     *  movementOn planned/extra-kcal fixtures (mezo-32m82) that need a specific number regardless
     *  of the athlete's body inputs. */
    public SportSessionEntity withKcal(SportSessionEntity session, Integer kcal) {
        session.setKcal(kcal);
        session.setKcalIsEstimate(kcal != null ? Boolean.FALSE : null);
        return sportSessionRepository.saveAndFlush(session);
    }

    /** A COMPLETED instance carrying a real {@code startedAt} — day-type resolution
     *  (mezo-d58h.7.4) has no other input: {@code createWorkoutInstance} leaves it null, and a
     *  training day with no start time is deliberately unresolvable (rest / training_am /
     *  training_pm follows the earliest start, the {@code resolveDayType.ts} convention). */
    public WorkoutSessionEntity createCompletedInstanceStartedAt(UUID createdBy,
        WorkoutSessionEntity template, LocalDate date, LocalTime localStart) {
        WorkoutSessionEntity s = createWorkoutInstance(createdBy, template, date, "completed");
        s.setStartedAt(date.atTime(localStart).atZone(ZoneId.systemDefault()).toInstant());
        return workoutSessionRepository.saveAndFlush(s);
    }

    /** Logged set inside an instance (T2 path — workoutSessionId set, side/note carried). */
    public ExerciseSetEntity createLoggedSet(UUID createdBy, UUID exerciseId, UUID workoutSessionId,
        int setIndex, String weightKg, int reps, int rir) {
        ExerciseSetEntity set = new ExerciseSetEntity();
        set.setCreatedBy(createdBy);
        set.setExerciseId(exerciseId);
        set.setWorkoutSessionId(workoutSessionId);
        set.setSetIndex(setIndex);
        set.setWeightKg(new BigDecimal(weightKg));
        set.setReps(reps);
        set.setRir(rir);
        return exerciseSetRepository.saveAndFlush(set);
    }

    /** Persist an exercise (e.g. after mutating anchor/targetRir on a factory-returned entity). */
    public ExerciseEntity save(ExerciseEntity exercise) {
        return exerciseRepository.saveAndFlush(exercise);
    }

    /**
     * A detached set carrying only kind + performance (weight/reps/rir) — the building block for
     * {@link #completedInstanceWithSets}, which fills in owner/exercise/instance/index before saving.
     */
    public ExerciseSetEntity set(String kind, BigDecimal weightKg, int reps, int rir) {
        ExerciseSetEntity s = new ExerciseSetEntity();
        s.setKind(kind);
        s.setWeightKg(weightKg);
        s.setReps(reps);
        s.setRir(rir);
        return s;
    }

    /**
     * A completed instance of {@code templateDayId} carrying one working set — the double-progression
     * reference the recommendation engine reads back.
     */
    public WorkoutSessionEntity completedInstanceWithWorkingSet(UUID createdBy, UUID templateDayId,
        UUID exerciseId, BigDecimal weightKg, int reps, int rir) {
        return completedInstanceWithSets(createdBy, templateDayId, exerciseId,
            sets -> sets.add(set("working", weightKg, reps, rir)));
    }

    /**
     * A completed instance of {@code templateDayId} with caller-built sets. The {@code builder} adds
     * {@link #set} rows (kind/weight/reps/rir); each is persisted against this instance and exercise
     * with an incrementing {@code setIndex} and {@code doneAt = now}.
     */
    public WorkoutSessionEntity completedInstanceWithSets(UUID createdBy, UUID templateDayId,
        UUID exerciseId, Consumer<List<ExerciseSetEntity>> builder) {
        WorkoutSessionEntity template = workoutSessionRepository.findById(templateDayId).orElseThrow();
        WorkoutSessionEntity instance = createWorkoutInstance(createdBy, template, LocalDate.now(), "completed");
        List<ExerciseSetEntity> sets = new ArrayList<>();
        builder.accept(sets);
        int setIndex = 0;
        for (ExerciseSetEntity s : sets) {
            s.setCreatedBy(createdBy);
            s.setExerciseId(exerciseId);
            s.setWorkoutSessionId(instance.getId());
            s.setSetIndex(setIndex++);
            s.setDoneAt(Instant.now());
            exerciseSetRepository.saveAndFlush(s);
        }
        return instance;
    }

    /**
     * A completed instance dated inside 1-based week {@code week}'s {@code startDate}-anchored
     * window, carrying {@code nSets} chest working sets at {@code rir} against a fresh chest
     * exercise (own template day, {@code targetRir} set explicitly) — the volume-rollover
     * "last week's performance" scenario builder ({@code VolumeArcContractIT}).
     * Uses {@link #createWorkoutInstance} + {@link #createLoggedSet} directly (unlike
     * {@link #completedInstanceWithSets}, which hardcodes {@code now()}) so the instance lands in
     * an arbitrary past/future week.
     */
    public WorkoutSessionEntity completedChestSetsInWeek(
        UUID createdBy, MesocycleEntity meso, int week, int nSets, int rir, int targetRir) {
        WorkoutSessionEntity template = createWorkoutSession(
            createdBy, meso.getId(), "Mell nap", "gym", 0, "planned");
        ExerciseEntity exercise = createExercise(createdBy, template.getId(), "Fekvenyomás", "chest", "compound");
        exercise.setTargetRir(targetRir);
        save(exercise);

        LocalDate date = meso.getStartDate().plusWeeks(week - 1L);
        WorkoutSessionEntity instance = createWorkoutInstance(createdBy, template, date, "completed");
        for (int i = 0; i < nSets; i++) {
            createLoggedSet(createdBy, exercise.getId(), instance.getId(), i, "60", 8, rir);
        }
        return instance;
    }

    public ExerciseFeedbackEntity createFeedback(UUID createdBy, UUID workoutSessionId, UUID exerciseId) {
        return createFeedback(createdBy, workoutSessionId, exerciseId, 3, 1, 2);
    }

    /** Explicit értékű set-debrief — a metrika-extraktor IT-k vezérléséhez (mezo-6ha5). */
    public ExerciseFeedbackEntity createFeedback(UUID createdBy, UUID workoutSessionId, UUID exerciseId,
        int pump, int jointPain, int workload) {
        ExerciseFeedbackEntity f = new ExerciseFeedbackEntity();
        f.setCreatedBy(createdBy);
        f.setWorkoutSessionId(workoutSessionId);
        f.setExerciseId(exerciseId);
        f.setPump(pump);
        f.setJointPain(jointPain);
        f.setWorkload(workload);
        return exerciseFeedbackRepository.saveAndFlush(f);
    }

    /** A debrief row with an explicit {@code created_at} (round 2 S5, bd mezo-d58h.7.5): the
     *  flat-feedback detector groups the NEWEST rows into workouts, so a fixture needs the order to
     *  be a fact rather than an insertion-time accident. Written, then backdated natively —
     *  {@code created_at} is {@code updatable = false}. */
    @Transactional
    public ExerciseFeedbackEntity createFeedbackAt(UUID createdBy, UUID workoutSessionId,
        UUID exerciseId, int pump, int jointPain, int workload, Instant createdAt) {
        ExerciseFeedbackEntity f = createFeedback(createdBy, workoutSessionId, exerciseId, pump,
            jointPain, workload);
        em.createNativeQuery("update exercise_feedback set created_at = :at where id = :id")
            .setParameter("at", createdAt).setParameter("id", f.getId()).executeUpdate();
        em.flush();
        em.clear();
        return exerciseFeedbackRepository.findById(f.getId()).orElseThrow();
    }

    public SportSessionEntity createSportSession(UUID createdBy, LocalDate date) {
        SportSessionEntity s = new SportSessionEntity();
        s.setCreatedBy(createdBy);
        s.setDate(date);
        // sport stays the entity default "volleyball".
        s.setTime("18:15");
        s.setDurationMin(90);
        s.setSetsPlayed(5);
        s.setIntensity(7);
        s.setRpe(new BigDecimal("6.8"));
        s.setShoulderStrain(6);
        s.setJumpCount(38);
        return sportSessionRepository.saveAndFlush(s);
    }

    /**
     * A sport session with NO clock time — legacy/seeded rows can carry a null {@code time} even
     * though every writer today stamps one ({@code SportService}); the window-query sort-order
     * parity test (mezo-jcpt.6 F2) needs this shape and no other populator method produces it.
     */
    public SportSessionEntity createSportSessionNoTime(UUID createdBy, LocalDate date, int durationMin) {
        SportSessionEntity s = new SportSessionEntity();
        s.setCreatedBy(createdBy);
        s.setDate(date);
        s.setDurationMin(durationMin);
        return sportSessionRepository.saveAndFlush(s);
    }

    /** A sport session at an explicit clock time — for tests pinning nearest-plan-match ordering
     *  (mezo-jcpt.6 F2) that need a specific time rather than the default 18:15/18:00. */
    public SportSessionEntity createSportSessionAt(UUID createdBy, LocalDate date, String time,
        int durationMin) {
        SportSessionEntity s = new SportSessionEntity();
        s.setCreatedBy(createdBy);
        s.setDate(date);
        s.setTime(time);
        s.setDurationMin(durationMin);
        return sportSessionRepository.saveAndFlush(s);
    }

    /** Explicit perc-terhelésű sport-session — a V3.4 derivált terhelés-metrika IT-khez (mezo-6ha5). */
    public SportSessionEntity createSportSession(UUID createdBy, LocalDate date, int durationMin) {
        SportSessionEntity s = new SportSessionEntity();
        s.setCreatedBy(createdBy);
        s.setDate(date);
        s.setTime("18:00");
        s.setDurationMin(durationMin);
        return sportSessionRepository.saveAndFlush(s);
    }

    /** A sport session of any modality — volleyball|cross|trx — with kind-appropriate effort. */
    public SportSessionEntity createSportSession(UUID createdBy, LocalDate date, String sport,
        Integer setsPlayed, Integer rounds, String rpe) {
        SportSessionEntity s = new SportSessionEntity();
        s.setCreatedBy(createdBy);
        s.setSport(sport);
        s.setDate(date);
        s.setTime("18:00");
        s.setDurationMin(60);
        s.setSetsPlayed(setsPlayed);
        s.setRounds(rounds);
        s.setRpe(new BigDecimal(rpe));
        return sportSessionRepository.saveAndFlush(s);
    }

    /**
     * A sport session on {@code date} carrying an explicit duration and shoulder-strain score
     * (nullable, 1..10) — the SHOULDER_STRAIN metric extractor's IT fixture (mezo-d58h.1).
     */
    public SportSessionEntity createSportSessionWithShoulderStrain(UUID createdBy, LocalDate date,
        int durationMin, Integer shoulderStrain) {
        SportSessionEntity s = new SportSessionEntity();
        s.setCreatedBy(createdBy);
        s.setDate(date);
        s.setTime("18:00");
        s.setDurationMin(durationMin);
        s.setShoulderStrain(shoulderStrain);
        return sportSessionRepository.saveAndFlush(s);
    }

    /**
     * A sport session on {@code date} carrying only an RPE — the recovery-needed flag's minimal
     * training-load seam ({@code MetricSeriesService.trainingRpe} reads {@code sport_session.rpe},
     * mezo-b3pp.18).
     */
    public SportSessionEntity createSportSessionWithRpe(UUID createdBy, LocalDate date, int rpe) {
        SportSessionEntity s = new SportSessionEntity();
        s.setCreatedBy(createdBy);
        s.setDate(date);
        s.setTime("18:00");
        s.setDurationMin(60);
        s.setRpe(BigDecimal.valueOf(rpe));
        return sportSessionRepository.saveAndFlush(s);
    }

    public GymScheduleSlotEntity createGymSlot(UUID createdBy, int dayOfWeek, String time) {
        GymScheduleSlotEntity s = new GymScheduleSlotEntity();
        s.setCreatedBy(createdBy);
        s.setDayOfWeek(dayOfWeek);
        s.setTime(time);
        return gymScheduleSlotRepository.saveAndFlush(s);
    }

    /** A gym slot with a controlled {@code created_at} — the missed_workouts schedule-creation
     *  clamp's test seam ({@code FlagLogPopulator.raiseAt} precedent). */
    @Transactional
    public GymScheduleSlotEntity createGymSlotAt(UUID createdBy, int dayOfWeek, String time, Instant createdAt) {
        GymScheduleSlotEntity s = createGymSlot(createdBy, dayOfWeek, time);
        em.createNativeQuery("update gym_schedule_slot set created_at = :at where id = :id")
            .setParameter("at", createdAt).setParameter("id", s.getId()).executeUpdate();
        em.clear();
        return gymScheduleSlotRepository.findById(s.getId()).orElseThrow();
    }

    public SportScheduleSlotEntity createScheduleSlot(UUID createdBy, int dayOfWeek, String time,
        int durationMin, String kind) {
        SportScheduleSlotEntity s = new SportScheduleSlotEntity();
        s.setCreatedBy(createdBy);
        s.setDayOfWeek(dayOfWeek);
        s.setTime(time);
        s.setDurationMin(durationMin);
        s.setKind(kind);
        s.setLocation("BVSC csarnok");
        s.setIntensityLabel("közepes");
        return sportScheduleSlotRepository.saveAndFlush(s);
    }

    public SportEventEntity createSportEvent(UUID createdBy, LocalDate date, String time, int durationMin) {
        SportEventEntity e = new SportEventEntity();
        e.setCreatedBy(createdBy);
        e.setDate(date);
        e.setTime(time);
        e.setDurationMin(durationMin);
        e.setKind("match");
        return sportEventRepository.saveAndFlush(e);
    }
}
