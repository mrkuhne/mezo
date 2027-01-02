package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.UpdateMesocyclePlanRequest;
import io.mrkuhne.mezo.feature.train.entity.json.MesoDayJson;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.mapper.TrainMapper;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.persistence.OwnershipGuard;
import java.time.DayOfWeek;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Replaces the whole weekly plan of a run that waits for its start (mezo-r36n9.593): the way a planned block takes two
 * alternating weeks, or gives them back. The days follow the template's rules ({@link AbTemplate}); a started run keeps
 * its kind of week.
 */
@Service
@RequiredArgsConstructor
public class MesocyclePlanService {

    private final MesocycleRepository mesocycles;
    private final WorkoutSessionRepository sessions;
    private final ExerciseRepository exercises;
    private final MesoTemplateService templates;
    private final TrainService trainService;
    private final MesocycleWeeksService weeksService;
    private final TechniquePlanService techniquePlanService;
    private final ExerciseStyler styler;
    private final TechniqueGuard techniqueGuard;
    private final TrainMapper mapper;

    @Transactional
    public MesocycleResponse replace(UUID owner, UUID id, UpdateMesocyclePlanRequest request) {
        MesocycleEntity run = mesocycles.findLockedByIdAndCreatedByAndDeletedFalse(id, owner)
            .orElseThrow(OwnershipGuard::notFound);
        if (!"planned".equals(run.getStatus())
            || sessions.existsByCreatedByAndMesocycleIdAndTemplateSessionIdIsNotNull(owner, id)) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error(ExerciseTechniqueService.RUN_NOT_EDITABLE).build(), HttpStatus.CONFLICT);
        }
        int weeks = request.getWeeks();
        List<MesoDayJson> incoming = AbTemplate.checked(mapper.toDaysJson(request.getDays()), weeks);
        List<MesoDayJson> days = AbTemplate.linked(styler.styleTemplateDays(templates.daysOf(owner, id), incoming,
            TrainingStyle.fromWire(run.getTrainingStyle())));
        techniqueGuard.validateDays(days);
        run.setSplit(AbTemplate.split(run.getSplit(), days));
        List<String> curve = request.getPhaseCurve().stream()
            .map(UpdateMesocyclePlanRequest.PhaseCurveEnum::getValue).toList();
        if (AbTemplate.alternates(days)) {
            curve = Rounds.curve(List.of(), weeks, 0);
            // the A and the B week are calendar weeks
            run.setStartDate(run.getStartDate().with(TemporalAdjusters.nextOrSame(DayOfWeek.MONDAY)));
        } else if (weeks < 4 || weeks > 8 || curve.size() != weeks) {
            throw MesocycleWeeksService.refused(MesocycleWeeksService.WEEKS_INVALID);
        }
        List<WorkoutSessionEntity> old = sessions.findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(owner, List.of(id));
        exercises.deleteAll(exercises.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(owner,
            old.stream().map(WorkoutSessionEntity::getId).toList()));
        sessions.deleteAll(old);
        trainService.stampDays(owner, id, mapper.toDayInputs(days));
        techniquePlanService.placeStartChallenges(owner, run);
        return weeksService.save(owner, run, weeks, curve, weeksService.today());
    }
}
