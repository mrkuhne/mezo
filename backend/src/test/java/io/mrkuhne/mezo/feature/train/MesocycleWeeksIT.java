package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.UpdateMesocycleWeeksRequest;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.train.entity.MesoTemplateEntity;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.MesoTemplatePopulator;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/**
 * Weeks and light week of a run (mezo-r36n9.288.28, spec 2026-12-08 §6.3). The populator template is 4 weeks
 * MEV · MAV · MRV · Deload; started two weeks ago, today is week 3. Values invented.
 */
class MesocycleWeeksIT extends ApiIntegrationTest {

    private static final String TEMPLATES = "/api/train/meso-templates";
    private static final String MESOCYCLES = "/api/train/mesocycles";
    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private MesoTemplatePopulator templatePopulator;

    private MesoTemplateEntity template() {
        return templatePopulator.template(databasePopulator.populateUser(ownerProperties.ownerEmail()));
    }

    private MesocycleResponse start(MesoTemplateEntity t, LocalDate on, MesoTemplateStartRequest.StatusEnum status,
                                    HttpHeaders auth) {
        return postForBody(TEMPLATES + "/" + t.getId() + "/start",
            MesoTemplateStartRequest.builder().startDate(on).status(status).build(), auth, HttpStatus.OK,
            MesocycleResponse.class);
    }

    private MesocycleResponse runningInWeek3(HttpHeaders auth) {
        return start(template(), LocalDate.now(BUD).minusWeeks(2), MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);
    }

    private <T> T weeks(UUID id, int weeks, Integer light, HttpHeaders auth, HttpStatus expect, Class<T> type) {
        return putForBody(MESOCYCLES + "/" + id + "/weeks",
            UpdateMesocycleWeeksRequest.builder().weeks(weeks).lightWeek(light).build(), auth, expect, type);
    }

    private static java.util.List<String> curve(MesocycleResponse r) {
        return r.getPhaseCurve().stream().map(p -> p.getValue()).toList();
    }

    @Test
    void extendWhileInTheLightWeekKeepsItAndAddsNoSecond() {
        HttpHeaders auth = ownerAuthHeaders();
        // started three weeks ago: today is week 4, the 4-week template's light week
        MesocycleResponse run = start(template(), LocalDate.now(BUD).minusWeeks(3),
            MesoTemplateStartRequest.StatusEnum.ACTIVE, auth);

        MesocycleResponse r = weeks(run.getId(), 6, null, auth, HttpStatus.OK, MesocycleResponse.class);
        assertThat(curve(r)).containsExactly("MEV", "MAV", "MRV", "Deload", "MRV", "MRV");

        // a light week asked for on top of the one already under way is ignored, not a second Deload
        MesocycleResponse again = weeks(run.getId(), 6, 6, auth, HttpStatus.OK, MesocycleResponse.class);
        assertThat(curve(again)).containsExactly("MEV", "MAV", "MRV", "Deload", "MRV", "MRV");
    }

    @Test
    void extendFourToSixMovesEndAndLightWeek() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);

        MesocycleResponse r = weeks(run.getId(), 6, 6, auth, HttpStatus.OK, MesocycleResponse.class);

        assertThat(r.getWeeks()).isEqualTo(6);
        assertThat(r.getEndDate()).isEqualTo(run.getStartDate().plusWeeks(6));
        assertThat(curve(r)).containsExactly("MEV", "MAV", "MRV", "MRV", "MRV", "Deload");
    }

    @Test
    void cutBelowCurrentWeekIs422() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);

        String body = weeks(run.getId(), 3, null, auth, HttpStatus.UNPROCESSABLE_CONTENT, String.class);

        assertHasRequestError(body, "TRAIN_MESO_WEEKS_INVALID");
    }

    @Test
    void lightWeekInThePastIs422() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);

        String body = weeks(run.getId(), 5, 2, auth, HttpStatus.UNPROCESSABLE_CONTENT, String.class);

        assertHasRequestError(body, "TRAIN_MESO_WEEKS_INVALID");
    }

    @Test
    void noLightWeekAllowed() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);

        MesocycleResponse r = weeks(run.getId(), 5, null, auth, HttpStatus.OK, MesocycleResponse.class);

        assertThat(curve(r)).containsExactly("MEV", "MAV", "MRV", "MRV", "MRV");
    }

    @Test
    void lightWeekPastTheEndMovesToTheLastWeek() {
        HttpHeaders auth = ownerAuthHeaders();
        MesoTemplateEntity t = template();
        MesocycleResponse planned = start(t, LocalDate.now(BUD).plusWeeks(2), MesoTemplateStartRequest.StatusEnum.PLANNED,
            auth);
        weeks(planned.getId(), 7, 7, auth, HttpStatus.OK, MesocycleResponse.class);

        MesocycleResponse r = weeks(planned.getId(), 5, 7, auth, HttpStatus.OK, MesocycleResponse.class);

        assertThat(curve(r)).hasSize(5).endsWith("Deload");
    }

    @Test
    void overlapWithPlannedIs409WithTitle() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        start(template(), run.getEndDate().plusWeeks(1), MesoTemplateStartRequest.StatusEnum.PLANNED, auth);

        String body = weeks(run.getId(), 7, null, auth, HttpStatus.CONFLICT, String.class);

        assertHasRequestError(body, "TRAIN_MESO_WEEKS_OVERLAP");
    }

    @Test
    void archivedRunIs409() {
        HttpHeaders auth = ownerAuthHeaders();
        MesocycleResponse run = runningInWeek3(auth);
        postForBody(MESOCYCLES + "/" + run.getId() + "/close", null, auth, HttpStatus.OK, MesocycleResponse.class);

        String body = weeks(run.getId(), 6, null, auth, HttpStatus.CONFLICT, String.class);

        assertHasRequestError(body, "TRAIN_RUN_NOT_EDITABLE");
    }
}
