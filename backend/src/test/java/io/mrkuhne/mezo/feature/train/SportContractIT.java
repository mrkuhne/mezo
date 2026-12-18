package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.SportScheduleSlotInput;
import io.mrkuhne.mezo.api.dto.SportScheduleSlotResponse;
import io.mrkuhne.mezo.api.dto.SportSessionCreateRequest;
import io.mrkuhne.mezo.api.dto.SportSessionResponse;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/** HTTP round-trips through the GENERATED T3 sport contract (api/openapi.yml). */
class SportContractIT extends ApiIntegrationTest {

    private static SportSessionCreateRequest.SportSessionCreateRequestBuilder sessionReq() {
        return SportSessionCreateRequest.builder()
            .duration(90).setsPlayed(5).rpe(new BigDecimal("7")).shoulderStrain(6);
    }

    private static SportScheduleSlotInput slot(int dayOfWeek, String time, int durationMin, String kind) {
        return SportScheduleSlotInput.builder()
            .dayOfWeek(dayOfWeek).time(time).durationMin(durationMin).kind(kind).build();
    }

    private static SportScheduleSlotInput slot(int dayOfWeek, String time, int durationMin, String kind, String sport) {
        return SportScheduleSlotInput.builder()
            .dayOfWeek(dayOfWeek).time(time).durationMin(durationMin).kind(kind).sport(sport).build();
    }

    // ---- 401s ------------------------------------------------------------------

    @Test
    void testLogSportSession_shouldReturn401_whenUnauthenticated() {
        postForBody("/api/train/sport-sessions", sessionReq().build(),
            null, HttpStatus.UNAUTHORIZED, Void.class);
    }

    @Test
    void testGetSportSchedule_shouldReturn401_whenUnauthenticated() {
        getForBody("/api/train/sport-schedule", null, HttpStatus.UNAUTHORIZED, Void.class);
    }

    @Test
    void testReplaceSportSchedule_shouldReturn401_whenUnauthenticated() {
        putForBody("/api/train/sport-schedule", List.of(slot(0, "18:15", 90, "training")),
            null, HttpStatus.UNAUTHORIZED, Void.class);
    }

    // ---- POST /sport-sessions ---------------------------------------------------

    @Test
    void testLogSportSession_shouldReturn201AndAppearInList_whenValid() {
        HttpHeaders auth = ownerAuthHeaders();

        // the session's date is defaulted from the SERVER's clock: capture the day AROUND the call
        // and accept either side, so a midnight between the two reads cannot flip the assert
        LocalDate dayBefore = LocalDate.now();
        SportSessionResponse created = postForBody("/api/train/sport-sessions",
            sessionReq().notes("kontrakt teszt").build(), auth, HttpStatus.CREATED, SportSessionResponse.class);
        LocalDate dayAfter = LocalDate.now();

        assertThat(created.getId()).isNotNull();
        assertThat(created.getDate()).isIn(dayBefore, dayAfter);
        assertThat(created.getSport()).isEqualTo("volleyball");
        assertThat(created.getIntensity()).isNull();
        assertThat(created.getJumpCount()).isNull();

        List<SportSessionResponse> sessions =
            getForList("/api/train/sport-sessions", auth, HttpStatus.OK, SportSessionResponse.class);
        assertThat(sessions).extracting(SportSessionResponse::getId).contains(created.getId());
    }

    @Test
    void testListSportSessions_shouldNarrowToTheWindow_whenFromAndToGiven() {
        HttpHeaders auth = ownerAuthHeaders();
        // today's session gets its date from the SERVER, so the window's upper bound is the day read
        // AFTER the post — a midnight in between would otherwise push the row past "to"
        LocalDate today = LocalDate.now();

        SportSessionResponse todaySession = postForBody("/api/train/sport-sessions",
            sessionReq().notes("ma").build(), auth, HttpStatus.CREATED, SportSessionResponse.class);
        LocalDate dayAfter = LocalDate.now();
        SportSessionResponse oldSession = postForBody("/api/train/sport-sessions",
            sessionReq().date(today.minusDays(90)).notes("regi").build(),
            auth, HttpStatus.CREATED, SportSessionResponse.class);

        // No params -> the historical whole-log read: both rows.
        assertThat(getForList("/api/train/sport-sessions", auth, HttpStatus.OK, SportSessionResponse.class))
            .extracting(SportSessionResponse::getId)
            .contains(todaySession.getId(), oldSession.getId());

        // A 4-week window -> only the recent one.
        List<SportSessionResponse> window = getForList(
            "/api/train/sport-sessions?from=" + today.minusDays(27) + "&to=" + dayAfter,
            auth, HttpStatus.OK, SportSessionResponse.class);
        assertThat(window).extracting(SportSessionResponse::getId)
            .contains(todaySession.getId())
            .doesNotContain(oldSession.getId());
    }

    @Test
    void testListSportSessions_shouldReturn400_whenFromIsAfterTo() {
        LocalDate today = LocalDate.now();
        String body = getForBody(
            "/api/train/sport-sessions?from=" + today + "&to=" + today.minusDays(1),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
        assertHasRequestError(body, "TRAIN_INVALID_DATE_RANGE");
    }

    @Test
    void testLogSportSession_shouldReturn400RequiredField_whenDurationMissing() {
        String body = postForBody("/api/train/sport-sessions",
            SportSessionCreateRequest.builder().setsPlayed(5).rpe(new BigDecimal("7")).shoulderStrain(6).build(),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(body, "duration", "VALIDATION_REQUIRED_FIELD");
    }

    @Test
    void testLogSportSession_shouldReturn400InvalidValue_whenRpeOutOfRange() {
        String body = postForBody("/api/train/sport-sessions",
            sessionReq().rpe(new BigDecimal("11")).build(),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(body, "rpe", "VALIDATION_INVALID_VALUE");
    }

    @Test
    void testLogSportSession_shouldReturn201WithoutLevelUp_whenCrossWithoutVolleyballFields() {
        SportSessionResponse created = postForBody("/api/train/sport-sessions",
            SportSessionCreateRequest.builder().sport("cross").duration(45).rounds(8)
                .rpe(new BigDecimal("8")).build(),
            ownerAuthHeaders(), HttpStatus.CREATED, SportSessionResponse.class);

        assertThat(created.getSport()).isEqualTo("cross");
        assertThat(created.getRounds()).isEqualTo(8);
        assertThat(created.getSetsPlayed()).isNull();
        assertThat(created.getLevelUp()).isNull(); // the XP world left (mezo-r36n9.97.5)
    }

    @Test
    void testLogSportSession_shouldReturn201_whenRunning() {
        SportSessionResponse created = postForBody("/api/train/sport-sessions",
            SportSessionCreateRequest.builder().sport("running").duration(35).rpe(new BigDecimal("6")).build(),
            ownerAuthHeaders(), HttpStatus.CREATED, SportSessionResponse.class);

        assertThat(created.getSport()).isEqualTo("running");
    }

    @Test
    void testLogSportSession_shouldReturn201_whenYoga() {
        // mezo-r36n9.500: the twelfth kind passes the contract pattern and the DB CHECK.
        SportSessionResponse created = postForBody("/api/train/sport-sessions",
            SportSessionCreateRequest.builder().sport("yoga").duration(60).rpe(new BigDecimal("4")).build(),
            ownerAuthHeaders(), HttpStatus.CREATED, SportSessionResponse.class);

        assertThat(created.getSport()).isEqualTo("yoga");
    }

    @Test
    void testLogSportSession_shouldReturn400InvalidValue_whenSportNotAllowed() {
        String body = postForBody("/api/train/sport-sessions",
            sessionReq().sport("kajak").build(),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(body, "sport", "VALIDATION_INVALID_VALUE");
    }

    // ---- GET/PUT /sport-schedule --------------------------------------------------

    @Test
    void testSportSchedule_shouldRoundTripFullReplace_whenPutTwice() {
        HttpHeaders auth = ownerAuthHeaders();

        assertThat(getForList("/api/train/sport-schedule", auth, HttpStatus.OK,
            SportScheduleSlotResponse.class)).isEmpty();

        List<SportScheduleSlotResponse> first = putForList("/api/train/sport-schedule",
            List.of(slot(0, "18:15", 90, "training"), slot(5, "10:00", 120, "match")), auth);
        assertThat(first).extracting(SportScheduleSlotResponse::getDayOfWeek).containsExactly(0, 5);

        List<SportScheduleSlotResponse> second = putForList("/api/train/sport-schedule",
            List.of(slot(2, "19:00", 60, "training")), auth);
        assertThat(second).hasSize(1);

        List<SportScheduleSlotResponse> after =
            getForList("/api/train/sport-schedule", auth, HttpStatus.OK, SportScheduleSlotResponse.class);
        assertThat(after).hasSize(1);
        assertThat(after.get(0).getDayOfWeek()).isEqualTo(2);
        assertThat(after.get(0).getKind()).isEqualTo(SportScheduleSlotResponse.KindEnum.TRAINING);
    }

    @Test
    void testReplaceSportSchedule_shouldReturn400InvalidValue_whenDayOfWeekOutOfRange() {
        // List<@Valid X> method validation -> ConstraintViolationException handler (T2 lesson).
        String body = putForBody("/api/train/sport-schedule", List.of(slot(7, "18:15", 90, "training")),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(body, "dayOfWeek", "VALIDATION_INVALID_VALUE");
    }

    @Test
    void testReplaceSportSchedule_shouldReturn400InvalidValue_whenKindUnknown() {
        String body = putForBody("/api/train/sport-schedule", List.of(slot(0, "18:15", 90, "race")),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(body, "kind", "VALIDATION_INVALID_VALUE");
    }

    @Test
    void testReplaceSportSchedule_shouldRoundTripMixedSportsAndDefaultVolleyball_whenMultiSlotDay() {
        HttpHeaders auth = ownerAuthHeaders();

        // Tue TRX noon + Tue volleyball evening on the SAME day, Thu TRX; omitted sport -> volleyball.
        List<SportScheduleSlotResponse> saved = putForList("/api/train/sport-schedule",
            List.of(slot(1, "12:00", 60, "training", "trx"),
                slot(1, "19:00", 90, "training", null),
                slot(3, "12:00", 60, "training", "trx")), auth);

        assertThat(saved).hasSize(3);
        assertThat(saved).extracting(SportScheduleSlotResponse::getDayOfWeek).containsExactly(1, 1, 3);
        assertThat(saved).extracting(SportScheduleSlotResponse::getSport)
            .containsExactly("trx", "volleyball", "trx");

        List<SportScheduleSlotResponse> after =
            getForList("/api/train/sport-schedule", auth, HttpStatus.OK, SportScheduleSlotResponse.class);
        assertThat(after).extracting(SportScheduleSlotResponse::getSport)
            .containsExactly("trx", "volleyball", "trx");
    }

    @Test
    void testReplaceSportSchedule_shouldRoundTripYoga_whenYogaSlot() {
        // mezo-r36n9.500: a weekly yoga slot.
        HttpHeaders auth = ownerAuthHeaders();
        putForList("/api/train/sport-schedule", List.of(slot(1, "07:00", 60, "training", "yoga")), auth);

        List<SportScheduleSlotResponse> after =
            getForList("/api/train/sport-schedule", auth, HttpStatus.OK, SportScheduleSlotResponse.class);
        assertThat(after).extracting(SportScheduleSlotResponse::getSport).containsExactly("yoga");
    }

    @Test
    void testReplaceSportSchedule_shouldRoundTripWidenedKinds_whenRunningFootballOther() {
        // Boop Sport S1 (mezo-r36n9.201): slots take the log's ten kinds + running.
        HttpHeaders auth = ownerAuthHeaders();
        putForList("/api/train/sport-schedule",
            List.of(slot(0, "07:00", 40, "training", "running"),
                slot(2, "19:00", 90, "match", "football"),
                slot(4, "18:00", 60, "training", "other")), auth);

        List<SportScheduleSlotResponse> after =
            getForList("/api/train/sport-schedule", auth, HttpStatus.OK, SportScheduleSlotResponse.class);
        assertThat(after).extracting(SportScheduleSlotResponse::getSport)
            .containsExactly("running", "football", "other");
    }

    @Test
    void testReplaceSportSchedule_shouldReturn400InvalidValue_whenSportUnknown() {
        String body = putForBody("/api/train/sport-schedule",
            List.of(slot(0, "18:15", 90, "training", "race")),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(body, "sport", "VALIDATION_INVALID_VALUE");
    }

    /** PUT returning a JSON array — deserialized via the shared ObjectMapper. */
    private List<SportScheduleSlotResponse> putForList(String uri, Object request, HttpHeaders auth) {
        String body = putForBody(uri, request, auth, HttpStatus.OK, String.class);
        try {
            return objectMapper.readValue(body, objectMapper.getTypeFactory()
                .constructCollectionType(List.class, SportScheduleSlotResponse.class));
        } catch (Exception e) {
            throw new IllegalStateException("Failed to deserialize slot list: " + body, e);
        }
    }
}
