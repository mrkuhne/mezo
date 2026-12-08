package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MesoDay;
import io.mrkuhne.mezo.api.dto.MesoTemplateResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.train.entity.MesoTemplateEntity;
import io.mrkuhne.mezo.feature.train.entity.TrainingYearBlockEntity;
import io.mrkuhne.mezo.feature.train.entity.TrainingYearPlanEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.TrainingYearBlockRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.YearGenerator;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.MesoTemplatePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.TrainingYearPlanPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/**
 * Delete a run in any state (mezo-r36n9.288.28, spec 2026-12-08 §6.2): the run goes, everything logged stays —
 * workouts, sets, records — and the template it came from stays. Values invented.
 */
class MesocycleDeleteIT extends ApiIntegrationTest {

    private static final String TEMPLATES = "/api/train/meso-templates";
    private static final String MESOCYCLES = "/api/train/mesocycles";
    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private MesoTemplatePopulator templatePopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private WorkoutSessionRepository sessionRepository;
    @Autowired private TrainingYearBlockRepository yearBlockRepository;
    @Autowired private TrainingYearPlanPopulator yearPlanPopulator;

    private UUID owner() {
        return databasePopulator.populateUser(ownerProperties.ownerEmail());
    }

    private MesocycleResponse start(MesoTemplateEntity t, LocalDate on, MesoTemplateStartRequest.StatusEnum status,
                                    HttpHeaders auth) {
        return postForBody(TEMPLATES + "/" + t.getId() + "/start",
            MesoTemplateStartRequest.builder().startDate(on).status(status).build(), auth, HttpStatus.OK,
            MesocycleResponse.class);
    }

    private MesocycleResponse running(MesoTemplateEntity t, HttpHeaders auth) {
        return start(t, LocalDate.now(BUD).minusWeeks(2), MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);
    }

    private boolean isListed(HttpHeaders auth, UUID id) {
        return getForList(MESOCYCLES, auth, HttpStatus.OK, MesocycleResponse.class).stream()
            .anyMatch(m -> m.getId().equals(id));
    }

    private MesoDay firstDay(HttpHeaders auth, UUID id) {
        return getForList(MESOCYCLES, auth, HttpStatus.OK, MesocycleResponse.class).stream()
            .filter(m -> m.getId().equals(id)).findFirst().orElseThrow().getDays().get(0);
    }

    @Test
    void deleteActiveRunReturns204AndHidesIt() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = running(templatePopulator.template(owner()), auth);

        deleteAndExpect(MESOCYCLES + "/" + run.getId(), auth, HttpStatus.NO_CONTENT);

        assertThat(isListed(auth, run.getId())).isFalse();
    }

    @Test
    void deleteKeepsLoggedWorkoutsAndRecords() {
        UUID owner = owner();
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = running(templatePopulator.template(owner), auth);
        MesoDay day = firstDay(auth, run.getId());
        WorkoutSessionEntity template = sessionRepository.findById(day.getId()).orElseThrow();
        WorkoutSessionEntity done = trainPopulator.createWorkoutInstance(owner, template,
            LocalDate.now(BUD).minusDays(1), "completed");
        UUID exerciseId = day.getExercises().get(0).getId();
        trainPopulator.createLoggedSet(owner, exerciseId, done.getId(), 1, "82.5", 8, 2,
            Instant.now().minusSeconds(86_400));
        String recordsBefore = getForBody("/api/train/exercise-records", auth, HttpStatus.OK, String.class);

        deleteAndExpect(MESOCYCLES + "/" + run.getId(), auth, HttpStatus.NO_CONTENT);

        assertThat(sessionRepository.findById(done.getId())).isPresent();
        assertThat(getForBody("/api/train/exercise-records", auth, HttpStatus.OK, String.class))
            .isEqualTo(recordsBefore).contains("82.5");
    }

    @Test
    void deletePausedPlannedAndArchived() {
        UUID owner = owner();
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse paused = running(templatePopulator.template(owner), auth);
        postForBody(MESOCYCLES + "/" + paused.getId() + "/pause", null, auth, HttpStatus.OK, MesocycleResponse.class);
        deleteAndExpect(MESOCYCLES + "/" + paused.getId(), auth, HttpStatus.NO_CONTENT);

        MesocycleResponse planned = start(templatePopulator.template(owner), LocalDate.now(BUD).plusWeeks(9),
            MesoTemplateStartRequest.StatusEnum.PLANNED, auth);
        deleteAndExpect(MESOCYCLES + "/" + planned.getId(), auth, HttpStatus.NO_CONTENT);

        MesocycleResponse archived = running(templatePopulator.template(owner), auth);
        postForBody(MESOCYCLES + "/" + archived.getId() + "/close", null, auth, HttpStatus.OK, MesocycleResponse.class);
        deleteAndExpect(MESOCYCLES + "/" + archived.getId(), auth, HttpStatus.NO_CONTENT);

        for (UUID id : new UUID[] {paused.getId(), planned.getId(), archived.getId()}) {
            assertThat(isListed(auth, id)).isFalse();
        }
    }

    @Test
    void deleteReleasesYearBlock() {
        UUID owner = owner();
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = running(templatePopulator.template(owner), auth);
        TrainingYearPlanEntity plan = yearPlanPopulator.plan(owner,
            LocalDate.now(BUD).with(java.time.temporal.TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY)),
            "back+biceps");
        TrainingYearBlockEntity saved = yearBlockRepository.findByPlanIdAndDeletedFalseOrderByOrdinalAsc(plan.getId())
            .get(0);
        saved.setMesocycleId(run.getId());
        saved.setStatus("running");
        yearBlockRepository.saveAndFlush(saved);

        deleteAndExpect(MESOCYCLES + "/" + run.getId(), auth, HttpStatus.NO_CONTENT);

        TrainingYearBlockEntity after = yearBlockRepository.findById(saved.getId()).orElseThrow();
        assertThat(after.getMesocycleId()).isNull();
        assertThat(after.getStatus()).isEqualTo(YearGenerator.PLANNED);
    }

    @Test
    void deleteWhileWorkoutRunningIs409() {
        UUID owner = owner();
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = running(templatePopulator.template(owner), auth);
        trainPopulator.startInstance(owner, firstDay(auth, run.getId()).getId());

        String body = exchangeForResponse(org.springframework.http.HttpMethod.DELETE,
            MESOCYCLES + "/" + run.getId(), null, auth).getBody();

        assertHasRequestError(body, "TRAIN_DAY_WORKOUT_RUNNING");
        assertThat(isListed(auth, run.getId())).isTrue();
    }

    @Test
    void deleteKeepsTemplate() {
        UUID owner = owner();
        HttpHeaders auth = ownerAuthHeaders();
        MesoTemplateEntity t = templatePopulator.template(owner);
        MesocycleResponse run = running(t, auth);

        deleteAndExpect(MESOCYCLES + "/" + run.getId(), auth, HttpStatus.NO_CONTENT);

        assertThat(getForList(TEMPLATES, auth, HttpStatus.OK, MesoTemplateResponse.class))
            .anyMatch(x -> x.getId().equals(t.getId()));
    }

    @Test
    void deleteOtherUsersRunIs404() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = running(templatePopulator.template(owner()), auth);
        RegisteredUser other = registerUser("delete-other");

        deleteAndExpect(MESOCYCLES + "/" + run.getId(), other.headers(), HttpStatus.NOT_FOUND);

        assertThat(isListed(auth, run.getId())).isTrue();
    }
}
