package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.MesoRerunResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesoTemplateUpsertRequest;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.feature.train.config.VolumeProperties;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesoTemplateEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.json.GymExerciseJson;
import io.mrkuhne.mezo.feature.train.entity.json.MesoDayJson;
import io.mrkuhne.mezo.feature.train.mapper.TrainMapper;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesoTemplateRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.TrainingYearBlockRepository;
import io.mrkuhne.mezo.feature.train.entity.TrainingYearBlockEntity;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.persistence.OwnershipGuard;
import java.time.Clock;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Meso TEMPLATE (plan document) service — the write half of the template/run split (mezo-meyc.1).
 * A {@code meso_template} row is the reusable blueprint the wizard saves; a {@code mesocycle} is
 * one RUN stamped from it, so:
 *
 * <ul>
 *   <li>{@link #create}/{@link #update} persist the whole plan as typed jsonb ({@code days},
 *       {@code volumePerMuscle}) — an update is a FULL replace, like the day-exercise PUT;</li>
 *   <li>{@link #delete} soft-deletes, so runs already started from the template survive intact;</li>
 *   <li>{@link #start} hands the plan to {@link TrainService#stampRun} to materialize a run;</li>
 *   <li>{@link #rerun} is the legacy bridge: a run born before the split has no template, so its
 *       own rows are folded back into one, linked onto the run and returned for a fresh start.</li>
 * </ul>
 *
 * <p>All finders are scoped by {@code createdBy}; a missing and a foreign template are both a 404
 * ({@code TRAIN_MESO_TEMPLATE_NOT_FOUND}). Per house rule only the write methods carry
 * method-level {@code @Transactional}.
 */
@Service
@RequiredArgsConstructor
public class MesoTemplateService {

    /** 409: restart / save-to-template need a run that is still running (mezo-r36n9.177). */
    public static final String MESO_NOT_ACTIVE = "TRAIN_MESO_NOT_ACTIVE";
    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    private final MesoTemplateRepository templateRepository;
    private final MesocycleRepository mesocycleRepository;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final ExerciseRepository exerciseRepository;
    private final TrainService trainService;
    private final TrainMapper mapper;
    private final ExerciseStyler styler;
    private final TechniqueGuard techniqueGuard;
    private final VolumeProperties volumeProperties;
    private final TrainingYearBlockRepository yearBlockRepository;
    private final ObjectProvider<Clock> clock;

    /** The owner's templates, oldest first, each carrying how many runs were started from it. */
    public List<MesoTemplateResponse> list(UUID createdBy) {
        List<MesoTemplateEntity> templates =
            templateRepository.findByCreatedByAndDeletedFalseOrderByCreatedAtAsc(createdBy);
        // One catalog read for the whole list's effective styles, never one per template.
        CatalogAttributes.Lookup stability = styler.lookupTemplates(templates);
        return templates.stream().map(t -> toResponse(t, stability)).toList();
    }

    @Transactional
    public MesoTemplateResponse create(UUID createdBy, MesoTemplateUpsertRequest req) {
        MesoTemplateEntity template = new MesoTemplateEntity();
        template.setCreatedBy(createdBy); // server-side ownership — never from the client
        applyUpsert(template, req);
        return toResponse(templateRepository.save(template));
    }

    @Transactional
    public MesoTemplateResponse update(UUID createdBy, UUID id, MesoTemplateUpsertRequest req) {
        MesoTemplateEntity template = ownedTemplateOrThrow(createdBy, id);
        List<String> storedSportGroups = template.getSportGroups();
        AbTemplate.keepsItsWeeks(template.getDays(), mapper.toDaysJson(req.getDays() != null ? req.getDays() : List.of()));
        applyUpsert(template, req);
        if (req.getSportGroups() == null) { // absent keeps (an older client must not wipe it); [] clears
            template.setSportGroups(storedSportGroups);
        }
        return toResponse(templateRepository.save(template));
    }

    @Transactional
    public void delete(UUID createdBy, UUID id) {
        // Soft delete (@SQLDelete): runs stamped from this template keep pointing at a real row.
        templateRepository.delete(ownedTemplateOrThrow(createdBy, id));
    }

    /** Stamps a mesocycle RUN from the stored plan on the requested date/status. */
    @Transactional
    public MesocycleResponse start(UUID createdBy, UUID templateId, MesoTemplateStartRequest req) {
        MesoTemplateEntity t = ownedTemplateOrThrow(createdBy, templateId);
        return trainService.stampRun(createdBy, new TrainService.StampSource(
            t.getId(), t.getTitle(), t.getShortTitle(), t.getGoal(), t.getGoalPreset(), req.getStartDate(),
            t.getWeeks(), t.getSplit(), t.getStyle(), t.getTrainingStyle(), t.getPhaseCurve(), t.getNotes(),
            req.getStatus().getValue(),
            mapper.toDayInputs(t.getDays()), mapper.toBaselines(t.getVolumePerMuscle()),
            t.getMusclePriorities(), t.getSportGroups(), t.isTechniquesEnabled(), req.getYearBlockId(), null));
    }

    /**
     * The template a run can be re-started from. A run created since the split already carries its
     * {@code templateId}; a legacy one gets a template materialized out of its own rows (metadata +
     * template days/exercises + volume-log landmarks) and linked back, so the answer is stable
     * across repeated calls.
     */
    @Transactional
    public MesoRerunResponse rerun(UUID createdBy, UUID mesocycleId) {
        MesocycleEntity run = OwnershipGuard.ownedOrThrow(
            mesocycleRepository.findById(mesocycleId), createdBy);
        if (run.getTemplateId() != null) {
            return MesoRerunResponse.builder().templateId(run.getTemplateId()).build();
        }

        MesoTemplateEntity template = new MesoTemplateEntity();
        template.setCreatedBy(createdBy);
        MesoTemplateEntity saved = templateRepository.save(snapshotInto(template, run, createdBy));

        run.setTemplateId(saved.getId()); // dirty-checked link-back — one legacy run, one template
        return MesoRerunResponse.builder().templateId(saved.getId()).build();
    }

    /**
     * Restarts the ACTIVE run from week 1 today, carrying its CURRENT state (mezo-r36n9.177, spec §5.5) — ONE
     * transaction: the run's days are read first, its template is found (or materialized for a legacy run) and, with
     * {@code updateTemplate}, overwritten; the year block it fills is released so the new run takes it over; the run
     * is closed exactly like {@link TrainService#closeMesocycle} (closedAt, frozen report, AI review after commit);
     * then a new active run is stamped from the captured state. Any failure — {@code SEASON_REQUIRED} included —
     * rolls all of it back. A block that alternates two weeks starts on a Monday (mezo-r36n9.623): on another day the new
     * run is planned for the next one and the old one goes on until then ({@link PlannedBlockStarter}); asked again, the
     * one already waiting is the answer. A paused old one would hold it back for ever, so that closes at once.
     */
    @Transactional
    public MesocycleResponse restart(UUID createdBy, UUID mesocycleId, boolean updateTemplate) {
        MesocycleEntity run = lockedActiveRun(createdBy, mesocycleId);
        List<MesoDayJson> days = daysOf(createdBy, run.getId());
        MesoTemplateEntity template = templateOf(createdBy, run, updateTemplate);
        LocalDate today = LocalDate.now(clock.getIfAvailable(Clock::systemUTC).withZone(ZONE));
        LocalDate start = AbTemplate.alternates(days) ? today.with(TemporalAdjusters.nextOrSame(DayOfWeek.MONDAY)) : today;
        boolean waits = start.isAfter(today);
        if (waits && "active".equals(run.getStatus())) {
            return mesocycleRepository.findByCreatedByAndStatusAndDeletedFalse(createdBy, "planned").stream()
                .filter(p -> start.equals(p.getStartDate()) && template.getId().equals(p.getTemplateId())).findFirst()
                .map(p -> trainService.assembleResponse(createdBy, p))
                .orElseGet(() -> stampAgain(createdBy, run, template, days, start, "planned", null));
        }

        // Release the year block this run fills (as supersedePlannedRuns does) so the restarted run is linked back
        // to the same block, not to whichever planned block happens to start nearest to today.
        UUID yearBlockId = null;
        for (TrainingYearBlockEntity b : yearBlockRepository.findByCreatedByAndMesocycleIdAndDeletedFalse(createdBy,
            run.getId())) {
            yearBlockId = yearBlockId != null ? yearBlockId : b.getId();
            b.setMesocycleId(null);
            b.setStatus(YearGenerator.PLANNED);
            yearBlockRepository.save(b);
        }

        trainService.closeMesocycle(createdBy, run.getId(), null);
        return stampAgain(createdBy, run, template, days, start, waits ? "planned" : "active", yearBlockId);
    }

    /** A new run with the state of {@code run}. */
    private MesocycleResponse stampAgain(UUID createdBy, MesocycleEntity run, MesoTemplateEntity template,
                                         List<MesoDayJson> days, LocalDate start, String status, UUID yearBlockId) {
        return trainService.stampRun(createdBy, new TrainService.StampSource(
            template.getId(), run.getTitle(), run.getShortTitle(), run.getGoal(), run.getGoalPreset(),
            start, run.getWeeks(), run.getSplit(),
            run.getStyle(), run.getTrainingStyle(), run.getPhaseCurve(), run.getNotes(), status,
            mapper.toDayInputs(days), null, run.getMusclePriorities(), run.getSportGroups(),
            run.isTechniquesEnabled(), yearBlockId, run.getWeeklyReviewMode()));
    }

    /**
     * Overwrites the run's template with the run's current state (a legacy run gets one created and linked);
     * idempotent, the run itself is untouched (mezo-r36n9.177). An archived run is 409.
     */
    @Transactional
    public MesoRerunResponse saveToTemplate(UUID createdBy, UUID mesocycleId) {
        MesocycleEntity run = mesocycleRepository.findLockedByIdAndCreatedByAndDeletedFalse(mesocycleId, createdBy)
            .orElseThrow(OwnershipGuard::notFound);
        if ("archived".equals(run.getStatus())) {
            throw notActive();
        }
        return MesoRerunResponse.builder().templateId(templateOf(createdBy, run, true).getId()).build();
    }

    private MesocycleEntity lockedActiveRun(UUID createdBy, UUID id) {
        MesocycleEntity run = mesocycleRepository.findLockedByIdAndCreatedByAndDeletedFalse(id, createdBy)
            .orElseThrow(OwnershipGuard::notFound);
        // A paused run restarts like a running one (mezo-r36n9.288.28).
        if (!"active".equals(run.getStatus()) && !"paused".equals(run.getStatus())) {
            throw notActive();
        }
        return run;
    }

    private static SystemRuntimeErrorException notActive() {
        return new SystemRuntimeErrorException(SystemMessage.error(MESO_NOT_ACTIVE).build(), HttpStatus.CONFLICT);
    }

    /**
     * The run's live template; a legacy run (none, or its template deleted) gets one materialized from its state and
     * linked. {@code overwrite} replaces an existing template's plan with the run's state.
     */
    private MesoTemplateEntity templateOf(UUID createdBy, MesocycleEntity run, boolean overwrite) {
        MesoTemplateEntity existing = run.getTemplateId() == null ? null : templateRepository
            .findByIdAndCreatedByAndDeletedFalse(run.getTemplateId(), createdBy).orElse(null);
        if (existing != null) {
            return overwrite ? templateRepository.save(snapshotInto(existing, run, createdBy)) : existing;
        }
        MesoTemplateEntity fresh = new MesoTemplateEntity();
        fresh.setCreatedBy(createdBy);
        MesoTemplateEntity saved = templateRepository.save(snapshotInto(fresh, run, createdBy));
        run.setTemplateId(saved.getId());
        return saved;
    }

    /**
     * Copies a run's plan state onto a template row (metadata + template days/exercises). Volume landmarks are config
     * (volume engine v2), so {@code volumePerMuscle} is left as it is.
     */
    private MesoTemplateEntity snapshotInto(MesoTemplateEntity template, MesocycleEntity run, UUID createdBy) {
        template.setTitle(run.getTitle());
        template.setShortTitle(run.getShortTitle());
        template.setGoal(run.getGoal());
        template.setGoalPreset(run.getGoalPreset());
        template.setMusclePriorities(
            run.getMusclePriorities() != null ? Map.copyOf(run.getMusclePriorities()) : null);
        template.setSportGroups(run.getSportGroups() != null ? List.copyOf(run.getSportGroups()) : null);
        template.setWeeks(run.getWeeks());
        template.setSplit(run.getSplit());
        template.setStyle(run.getStyle());
        template.setTrainingStyle(run.getTrainingStyle());
        template.setTechniquesEnabled(run.isTechniquesEnabled());
        template.setPhaseCurve(List.copyOf(run.getPhaseCurve()));
        template.setNotes(run.getNotes());
        template.setDays(daysOf(createdBy, run.getId()));
        return template;
    }

    /** Does this template alternate an A and a B week (mezo-r36n9.593)? False when it is gone. */
    public boolean alternates(UUID createdBy, UUID id) {
        return templateRepository.findByIdAndCreatedByAndDeletedFalse(id, createdBy)
            .map(t -> AbTemplate.alternates(t.getDays())).orElse(false);
    }

    /** Ownership gate: a missing row and a foreign row are indistinguishable to the caller (404). */
    MesoTemplateEntity ownedTemplateOrThrow(UUID createdBy, UUID id) {
        return templateRepository.findByIdAndCreatedByAndDeletedFalse(id, createdBy)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("TRAIN_MESO_TEMPLATE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }

    /**
     * Full replace of the plan document — every field comes from the request, except the training
     * style fields (mezo-r36n9.79): the frozen web client never sends them, so when the request omits
     * them the block style and each exercise's style/rest/overrides are carried over from the stored
     * document (see {@link ExerciseStyler#carry}); then every exercise is stamped under the style.
     */
    private void applyUpsert(MesoTemplateEntity template, MesoTemplateUpsertRequest req) {
        template.setTitle(req.getTitle());
        template.setShortTitle(req.getShortTitle());
        template.setGoal(req.getGoal());
        template.setGoalPreset(req.getGoalPreset());
        // Normalize {} to NULL just like TrainService#updateMusclePriorities does for a run's PUT
        // (mezo-3m5m final review, fix 4) — otherwise an empty map persists here while the run
        // path normalizes it away, an observable asymmetry between the two upsert paths.
        // PriorityTier.normalize also drops redundant `grow` entries and 400s on unknown tier
        // values, same as the run PUT (mezo-ltk0, tier-review follow-up 2).
        Map<String, String> normalizedPriorities = PriorityTier.normalize(req.getMusclePriorities());
        template.setMusclePriorities(normalizedPriorities.isEmpty() ? null : normalizedPriorities);
        template.setSportGroups(SportGroups.normalize(req.getSportGroups(), volumeProperties.baselines().keySet()));
        template.setWeeks(req.getWeeks());
        template.setStyle(req.getStyle());
        List<MesoDayJson> incoming = AbTemplate.checked(
            mapper.toDaysJson(req.getDays() != null ? req.getDays() : List.of()), req.getWeeks());
        boolean alternates = AbTemplate.alternates(incoming);
        template.setSplit(AbTemplate.split(req.getSplit(), incoming));
        // Two alternating weeks climb by full rounds: the curve is the server's, not the client's (mezo-r36n9.593).
        template.setPhaseCurve(alternates ? Rounds.curve(List.of(), req.getWeeks(), 0) : req.getPhaseCurve().stream()
            .map(MesoTemplateUpsertRequest.PhaseCurveEnum::getValue).toList());
        template.setNotes(req.getNotes());
        String style = req.getTrainingStyle() != null
            ? req.getTrainingStyle().getValue() : template.getTrainingStyle();
        template.setTrainingStyle(style);
        template.setDays(AbTemplate.linked(
            styler.styleTemplateDays(template.getDays(), incoming, TrainingStyle.fromWire(style))));
        techniqueGuard.validateDays(template.getDays()); // 400 on a free exercise, a 2nd challenge, ...
        // absent keeps the stored flag (the frozen web client never sends it); a create starts false
        if (req.getTechniquesEnabled() != null) {
            template.setTechniquesEnabled(req.getTechniquesEnabled());
        }
        template.setVolumePerMuscle(mapper.toBaselinesJson(req.getVolumePerMuscle()));
    }

    private MesoTemplateResponse toResponse(MesoTemplateEntity template) {
        return toResponse(template, styler.lookup(template.getDays().stream()
            .flatMap(d -> d.exercises().stream()).toList(), TrainingStyle.fromWire(template.getTrainingStyle())));
    }

    private MesoTemplateResponse toResponse(MesoTemplateEntity template, CatalogAttributes.Lookup stability) {
        MesoTemplateResponse response = mapper.toTemplateResponse(template);
        TrainingStyle block = TrainingStyle.fromWire(template.getTrainingStyle());
        // The mapped days mirror the stored days one-to-one, in order.
        for (int d = 0; d < template.getDays().size(); d++) {
            List<GymExerciseJson> stored = template.getDays().get(d).exercises();
            for (int e = 0; e < stored.size(); e++) {
                GymExerciseJson ex = stored.get(e);
                response.getDays().get(d).getExercises().get(e).setEffectiveTrainingStyle(
                    styler.effective(ex.trainingStyle(), ex.type(), ex.catalogId(), block, stability,
                        ex.countsTowardVolume()));
            }
        }
        response.setRunCount((int) mesocycleRepository
            .countByTemplateIdAndCreatedByAndDeletedFalse(template.getId(), template.getCreatedBy()));
        return response;
    }

    /** The run's TEMPLATE days (instances carry a templateSessionId) folded back into the plan jsonb. */
    List<MesoDayJson> daysOf(UUID createdBy, UUID mesocycleId) {
        List<WorkoutSessionEntity> days = workoutSessionRepository
            .findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(createdBy, List.of(mesocycleId))
            .stream().filter(s -> s.getTemplateSessionId() == null).toList();
        if (days.isEmpty()) {
            return List.of();
        }
        Map<UUID, List<ExerciseEntity>> exercisesByDay = exerciseRepository
            .findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(
                createdBy, days.stream().map(WorkoutSessionEntity::getId).toList())
            .stream().collect(Collectors.groupingBy(ExerciseEntity::getWorkoutSessionId));
        return days.stream()
            .map(d -> new MesoDayJson(d.getDayLabel(), d.getType(), d.getMuscle(), d.isMuscleAccent(),
                d.getNote(), mapper.toExercisesJson(exercisesByDay.getOrDefault(d.getId(), List.of())),
                d.getWeekVariant(), d.getWorkoutKey()))
            .toList();
    }
}
