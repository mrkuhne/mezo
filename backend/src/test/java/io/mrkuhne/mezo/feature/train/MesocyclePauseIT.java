package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MesoTemplateResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.WorkoutTodayResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.train.entity.MesoTemplateEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.fixture.AbBlock;
import io.mrkuhne.mezo.support.populator.MesoTemplatePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/**
 * Pause and resume a running block (mezo-r36n9.288.28, spec 2026-12-08 §6.1): a paused run trains nothing but is
 * still the current run; resume moves the dates by whole weeks so today falls in the week it stopped in, pushes a
 * planned run that is in the way, and is an undo on the pause day. Values invented.
 */
class MesocyclePauseIT extends ApiIntegrationTest {

    private static final String TEMPLATES = "/api/train/meso-templates";
    private static final String MESOCYCLES = "/api/train/mesocycles";
    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private MesoTemplatePopulator templatePopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private MesocycleRepository mesocycleRepository;

    private UUID owner() {
        return databasePopulator.populateUser(ownerProperties.ownerEmail());
    }

    private static LocalDate today() {
        return LocalDate.now(BUD);
    }

    private MesocycleResponse start(MesoTemplateEntity t, LocalDate on, MesoTemplateStartRequest.StatusEnum status,
                                    HttpHeaders auth) {
        return postForBody(TEMPLATES + "/" + t.getId() + "/start",
            MesoTemplateStartRequest.builder().startDate(on).status(status).build(), auth, HttpStatus.OK,
            MesocycleResponse.class);
    }

    /** An active run started two weeks ago: today is its week 3. */
    private MesocycleResponse runningInWeek3(HttpHeaders auth) {
        return start(templatePopulator.template(owner()), today().minusWeeks(2),
            MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);
    }

    private MesocycleResponse listed(HttpHeaders auth, UUID id) {
        return getForList(MESOCYCLES, auth, HttpStatus.OK, MesocycleResponse.class).stream()
            .filter(m -> m.getId().equals(id)).findFirst().orElseThrow();
    }

    private MesocycleResponse pause(UUID id, HttpHeaders auth) {
        return postForBody(MESOCYCLES + "/" + id + "/pause", null, auth, HttpStatus.OK, MesocycleResponse.class);
    }

    private MesocycleResponse resume(UUID id, HttpHeaders auth) {
        return postForBody(MESOCYCLES + "/" + id + "/resume", null, auth, HttpStatus.OK, MesocycleResponse.class);
    }

    /** Moves a paused run's dates and pause day {@code days} into the past — as if the pause had been that long. */
    private void ageThePause(UUID id, int days) {
        MesocycleEntity m = mesocycleRepository.findById(id).orElseThrow();
        m.setStartDate(m.getStartDate().minusDays(days));
        m.setEndDate(m.getEndDate().minusDays(days));
        m.setPausedOn(m.getPausedOn().minusDays(days));
        mesocycleRepository.saveAndFlush(m);
    }

    @Test
    void pauseSetsPausedStatusDayAndWeek() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);

        MesocycleResponse paused = pause(run.getId(), auth);

        assertThat(paused.getStatus()).isEqualTo(MesocycleResponse.StatusEnum.PAUSED);
        assertThat(paused.getPausedOn()).isEqualTo(today());
        assertThat(paused.getPausedWeek()).isEqualTo(3);
    }

    @Test
    void pauseIsIdempotent() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        pause(run.getId(), auth);

        MesocycleResponse again = pause(run.getId(), auth);

        assertThat(again.getStatus()).isEqualTo(MesocycleResponse.StatusEnum.PAUSED);
        assertThat(again.getPausedWeek()).isEqualTo(3);
    }

    @Test
    void pauseOnPlannedRunIs409() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse planned = start(templatePopulator.template(owner()), today().plusWeeks(1),
            MesoTemplateStartRequest.StatusEnum.PLANNED, auth);

        String body = postForBody(MESOCYCLES + "/" + planned.getId() + "/pause", null, auth, HttpStatus.CONFLICT,
            String.class);

        assertHasRequestError(body, "TRAIN_MESO_NOT_ACTIVE");
    }

    @Test
    void pauseWhileWorkoutRunningIs409() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        trainPopulator.startInstance(owner(), listed(auth, run.getId()).getDays().get(0).getId());

        String body = postForBody(MESOCYCLES + "/" + run.getId() + "/pause", null, auth, HttpStatus.CONFLICT,
            String.class);

        assertHasRequestError(body, "TRAIN_DAY_WORKOUT_RUNNING");
    }

    @Test
    void resumeSameDayIsUndo() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        pause(run.getId(), auth);

        MesocycleResponse back = resume(run.getId(), auth);

        assertThat(back.getStatus()).isEqualTo(MesocycleResponse.StatusEnum.ACTIVE);
        assertThat(back.getStartDate()).isEqualTo(run.getStartDate());
        assertThat(back.getEndDate()).isEqualTo(run.getEndDate());
        assertThat(back.getPausedOn()).isNull();
        assertThat(back.getPausedWeek()).isNull();
    }

    @Test
    void resumeAfterTwoWeeksShiftsByWholeWeeks() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        pause(run.getId(), auth);
        ageThePause(run.getId(), 15);

        MesocycleResponse back = resume(run.getId(), auth);

        // 15 days back puts today in week 5; two whole weeks forward puts it in week 3 again.
        assertThat(back.getStartDate()).isEqualTo(run.getStartDate().minusDays(1));
        assertThat(back.getEndDate()).isEqualTo(run.getEndDate().minusDays(1));
        assertThat(back.getCurrentWeek()).isEqualTo(3);
    }

    @Test
    void resumeOnActiveRunIs409() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);

        String body = postForBody(MESOCYCLES + "/" + run.getId() + "/resume", null, auth, HttpStatus.CONFLICT,
            String.class);

        assertHasRequestError(body, "TRAIN_MESO_NOT_PAUSED");
    }

    @Test
    void resumeAfterAPauseLongerThanTheRunPushesThePlannedRunToo() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        pause(run.getId(), auth);
        ageThePause(run.getId(), 56);   // paused eight weeks ago: the planned run's start is already past
        LocalDate agedEnd = run.getEndDate().minusDays(56);
        MesocycleEntity next = trainPopulator.createMesocycle(owner(), "Következő", "planned");
        next.setStartDate(agedEnd);
        next.setEndDate(agedEnd.plusWeeks(4));
        mesocycleRepository.saveAndFlush(next);

        MesocycleResponse back = resume(run.getId(), auth);

        MesocycleResponse moved = listed(auth, next.getId());
        assertThat(moved.getStartDate()).isEqualTo(back.getEndDate());
        assertThat(moved.getEndDate()).isEqualTo(back.getEndDate().plusWeeks(4));
    }

    @Test
    void activatingAPausedRunIs409SoItGoesThroughResume() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        pause(run.getId(), auth);

        String body = postForBody(MESOCYCLES + "/" + run.getId() + "/activate", null, auth, HttpStatus.CONFLICT,
            String.class);
        assertHasRequestError(body, "TRAIN_MESO_NOT_ACTIVE");
    }

    @Test
    void resumePushesPlannedRunLater() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        pause(run.getId(), auth);
        ageThePause(run.getId(), 14);
        LocalDate agedEnd = run.getEndDate().minusDays(14);
        MesocycleResponse next = start(templatePopulator.template(owner()), agedEnd,
            MesoTemplateStartRequest.StatusEnum.PLANNED, auth);

        MesocycleResponse back = resume(run.getId(), auth);

        MesocycleResponse moved = listed(auth, next.getId());
        assertThat(back.getEndDate()).isEqualTo(run.getEndDate());
        assertThat(moved.getStartDate()).isEqualTo(back.getEndDate());
        assertThat(moved.getEndDate()).isEqualTo(next.getEndDate().plusDays(14));
    }

    @Test
    void pausedRunHasNoWorkoutToday() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        pause(run.getId(), auth);

        WorkoutTodayResponse today = getForBody("/api/train/workouts/today", auth, HttpStatus.OK,
            WorkoutTodayResponse.class);

        assertThat(today.getTemplateSessionId()).isNull();
        assertThat(today.getExercises()).isNullOrEmpty();
    }

    @Test
    void pausedRunStillListedAsCurrentAndRestartable() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        pause(run.getId(), auth);

        assertThat(listed(auth, run.getId()).getStatus()).isEqualTo(MesocycleResponse.StatusEnum.PAUSED);
        MesocycleResponse fresh = postForBody(MESOCYCLES + "/" + run.getId() + "/restart", null, auth, HttpStatus.OK,
            MesocycleResponse.class);

        assertThat(fresh.getStatus()).isEqualTo(MesocycleResponse.StatusEnum.ACTIVE);
        assertThat(listed(auth, run.getId()).getStatus()).isEqualTo(MesocycleResponse.StatusEnum.ARCHIVED);
    }

    @Test
    void startingAnotherClosesPausedWithReport() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        pause(run.getId(), auth);

        start(templatePopulator.template(owner()), today(), MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);

        MesocycleResponse closed = listed(auth, run.getId());
        assertThat(closed.getStatus()).isEqualTo(MesocycleResponse.StatusEnum.ARCHIVED);
        assertThat(closed.getClosedAt()).isNotNull();
        assertThat(closed.getHasReport()).isTrue();
        List<MesocycleResponse> current = getForList(MESOCYCLES, auth, HttpStatus.OK, MesocycleResponse.class).stream()
            .filter(m -> m.getStatus() == MesocycleResponse.StatusEnum.ACTIVE
                || m.getStatus() == MesocycleResponse.StatusEnum.PAUSED).toList();
        assertThat(current).hasSize(1);
    }

    /** A block that alternates two weeks starts on a Monday only (mezo-r36n9.593): pushed by a resume too. */
    @Test
    void resumePushesAnAlternatingPlannedRunToAMonday() {
        HttpHeaders auth = ownerAuthHeaders();
        LocalDate on = today().minusWeeks(2);
        MesocycleResponse run = start(templatePopulator.template(owner()),
            on.getDayOfWeek() == DayOfWeek.MONDAY ? on.plusDays(1) : on, MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);
        pause(run.getId(), auth);
        ageThePause(run.getId(), 14);
        MesoTemplateResponse alternating = postForBody(TEMPLATES, AbBlock.template(7), auth, HttpStatus.OK,
            MesoTemplateResponse.class);
        MesocycleResponse next = postForBody(TEMPLATES + "/" + alternating.getId() + "/start",
            MesoTemplateStartRequest.builder()
                .startDate(run.getEndDate().minusDays(14).with(TemporalAdjusters.nextOrSame(DayOfWeek.MONDAY)))
                .status(MesoTemplateStartRequest.StatusEnum.PLANNED).build(), auth, HttpStatus.OK, MesocycleResponse.class);

        MesocycleResponse back = resume(run.getId(), auth);

        MesocycleResponse moved = listed(auth, next.getId());
        assertThat(moved.getStartDate()).isEqualTo(back.getEndDate().with(TemporalAdjusters.nextOrSame(DayOfWeek.MONDAY)))
            .isNotEqualTo(back.getEndDate());
        assertThat(moved.getEndDate()).isEqualTo(moved.getStartDate().plusWeeks(7));
    }
}
