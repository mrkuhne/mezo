package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MesoDay;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.RenameMesocycleDayRequest;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.MesoTemplatePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/** Rename a day of a run (mezo-r36n9.288.28, spec 2026-12-08 §6.6). Values invented. */
class MesocycleDayRenameIT extends ApiIntegrationTest {

    private static final String TEMPLATES = "/api/train/meso-templates";
    private static final String MESOCYCLES = "/api/train/mesocycles";
    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private MesoTemplatePopulator templatePopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private WorkoutSessionRepository sessionRepository;

    private UUID owner() {
        return databasePopulator.populateUser(ownerProperties.ownerEmail());
    }

    private MesocycleResponse start(LocalDate on, MesoTemplateStartRequest.StatusEnum status, HttpHeaders auth) {
        return postForBody(TEMPLATES + "/" + templatePopulator.template(owner()).getId() + "/start",
            MesoTemplateStartRequest.builder().startDate(on).status(status).build(), auth, HttpStatus.OK,
            MesocycleResponse.class);
    }

    private MesoDay firstDay(HttpHeaders auth, UUID id) {
        return getForList(MESOCYCLES, auth, HttpStatus.OK, MesocycleResponse.class).stream()
            .filter(m -> m.getId().equals(id)).findFirst().orElseThrow().getDays().get(0);
    }

    private <T> T rename(UUID run, UUID day, String name, HttpHeaders auth, HttpStatus expect, Class<T> type) {
        return patchForBody(MESOCYCLES + "/" + run + "/days/" + day,
            RenameMesocycleDayRequest.builder().type(name).build(), auth, expect, type);
    }

    @Test
    void renameTrimsAndSaves() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = start(LocalDate.now(BUD), MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);
        MesoDay day = firstDay(auth, run.getId());

        rename(run.getId(), day.getId(), "  Felső B  ", auth, HttpStatus.OK, MesocycleResponse.class);

        assertThat(firstDay(auth, run.getId()).getType()).isEqualTo("Felső B");
    }

    @Test
    void emptyOrOver40Is422() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = start(LocalDate.now(BUD), MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);
        MesoDay day = firstDay(auth, run.getId());

        assertHasRequestError(rename(run.getId(), day.getId(), "   ", auth, HttpStatus.UNPROCESSABLE_CONTENT,
            String.class), "TRAIN_DAY_NAME_INVALID");
        assertHasRequestError(rename(run.getId(), day.getId(), "x".repeat(41), auth, HttpStatus.UNPROCESSABLE_CONTENT,
            String.class), "TRAIN_DAY_NAME_INVALID");
    }

    @Test
    void archivedRunIs409() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = start(LocalDate.now(BUD), MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);
        MesoDay day = firstDay(auth, run.getId());
        postForBody(MESOCYCLES + "/" + run.getId() + "/close", null, auth, HttpStatus.OK, MesocycleResponse.class);

        assertHasRequestError(rename(run.getId(), day.getId(), "Felső B", auth, HttpStatus.CONFLICT, String.class),
            "TRAIN_RUN_NOT_EDITABLE");
    }

    @Test
    void loggedSessionKeepsItsName() {
        UUID owner = owner();
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = start(LocalDate.now(BUD), MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);
        MesoDay day = firstDay(auth, run.getId());
        WorkoutSessionEntity done = trainPopulator.createWorkoutInstance(owner,
            sessionRepository.findById(day.getId()).orElseThrow(), LocalDate.now(BUD).minusDays(1), "completed");

        rename(run.getId(), day.getId(), "Felső B", auth, HttpStatus.OK, MesocycleResponse.class);

        assertThat(sessionRepository.findById(done.getId()).orElseThrow().getType()).isEqualTo(day.getType());
    }

    @Test
    void pausedAndPlannedAllowed() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = start(LocalDate.now(BUD).minusWeeks(1), MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);
        postForBody(MESOCYCLES + "/" + run.getId() + "/pause", null, auth, HttpStatus.OK, MesocycleResponse.class);
        rename(run.getId(), firstDay(auth, run.getId()).getId(), "Szünet alatt", auth, HttpStatus.OK,
            MesocycleResponse.class);
        MesocycleResponse planned = start(LocalDate.now(BUD).plusWeeks(8), MesoTemplateStartRequest.StatusEnum.PLANNED,
            auth);

        rename(planned.getId(), firstDay(auth, planned.getId()).getId(), "Később", auth, HttpStatus.OK,
            MesocycleResponse.class);

        assertThat(firstDay(auth, planned.getId()).getType()).isEqualTo("Később");
        assertThat(firstDay(auth, run.getId()).getType()).isEqualTo("Szünet alatt");
    }
}
