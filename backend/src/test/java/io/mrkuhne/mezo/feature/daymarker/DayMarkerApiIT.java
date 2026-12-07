package io.mrkuhne.mezo.feature.daymarker;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.DayMarkerList;
import io.mrkuhne.mezo.api.dto.DayMarkerResponse;
import io.mrkuhne.mezo.api.dto.SetDayMarkerRequest;
import io.mrkuhne.mezo.feature.biometrics.checkin.config.OwnerZoneProperties;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/** HTTP round-trips through the generated {@code DayMarkerApi} contract (mezo-r36n9.288.5). */
class DayMarkerApiIT extends ApiIntegrationTest {

    @Autowired private OwnerZoneProperties ownerZone;

    private LocalDate today() { return LocalDate.now(ownerZone.zoneId()); }

    private DayMarkerResponse put(HttpHeaders auth, LocalDate date, String kind, int count) {
        return putForBody("/api/day-markers/" + date + "/" + kind, SetDayMarkerRequest.builder().count(count).build(),
            auth, HttpStatus.OK, DayMarkerResponse.class);
    }

    private DayMarkerList list(HttpHeaders auth, LocalDate from, LocalDate to) {
        return getForBody("/api/day-markers?from=" + from + "&to=" + to, auth, HttpStatus.OK, DayMarkerList.class);
    }

    @Test
    void testSetDayMarker_shouldUpsertOneRow_whenSetTwice() {
        HttpHeaders auth = ownerAuthHeaders();
        put(auth, today(), "CAFFEINE", 1);
        DayMarkerResponse second = put(auth, today(), "CAFFEINE", 3);

        assertThat(second.getCount()).isEqualTo(3);
        DayMarkerList read = list(auth, today(), today());
        assertThat(read.getItems()).singleElement().satisfies(m -> {
            assertThat(m.getKind()).isEqualTo("CAFFEINE");
            assertThat(m.getCount()).isEqualTo(3);
            assertThat(m.getDate()).isEqualTo(today());
        });
    }

    @Test
    void testListDayMarkers_shouldReturnRangeOldestFirst_andOmitNeverSetDays() {
        HttpHeaders auth = ownerAuthHeaders();
        put(auth, today(), "ALCOHOL", 0);
        put(auth, today().minusDays(2), "CAFFEINE", 2);
        put(auth, today().minusDays(2), "ALCOHOL", 1);

        DayMarkerList read = list(auth, today().minusDays(6), today());

        assertThat(read.getItems()).extracting(DayMarkerResponse::getDate, DayMarkerResponse::getKind, DayMarkerResponse::getCount)
            .containsExactly(
                org.assertj.core.groups.Tuple.tuple(today().minusDays(2), "ALCOHOL", 1),
                org.assertj.core.groups.Tuple.tuple(today().minusDays(2), "CAFFEINE", 2),
                org.assertj.core.groups.Tuple.tuple(today(), "ALCOHOL", 0));
    }

    @Test
    void testSetDayMarker_shouldReturn400_whenDateOutsideWindowOrCountOrKindInvalid() {
        HttpHeaders auth = ownerAuthHeaders();
        String old = putForBody("/api/day-markers/" + today().minusDays(8) + "/CAFFEINE",
            SetDayMarkerRequest.builder().count(1).build(), auth, HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(old, "date", "DAY_MARKER_DATE_OUT_OF_WINDOW");

        String future = putForBody("/api/day-markers/" + today().plusDays(2) + "/CAFFEINE",
            SetDayMarkerRequest.builder().count(1).build(), auth, HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(future, "date", "DAY_MARKER_DATE_OUT_OF_WINDOW");

        String count = putForBody("/api/day-markers/" + today() + "/CAFFEINE",
            SetDayMarkerRequest.builder().count(31).build(), auth, HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(count, "count", "VALIDATION_INVALID_VALUE");

        putForBody("/api/day-markers/" + today() + "/SUGAR",
            SetDayMarkerRequest.builder().count(1).build(), auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testListDayMarkers_shouldReturn400_whenRangeInvalid() {
        HttpHeaders auth = ownerAuthHeaders();
        getForBody("/api/day-markers?from=" + today() + "&to=" + today().minusDays(1), auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/day-markers?from=" + today().minusDays(62) + "&to=" + today(), auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testDayMarkers_shouldBeIsolatedPerUser() {
        put(ownerAuthHeaders(), today(), "ALCOHOL", 2);
        RegisteredUser other = registerUser("Masik");

        assertThat(list(other.headers(), today(), today()).getItems()).isEmpty();
        put(other.headers(), today(), "ALCOHOL", 5);
        assertThat(list(ownerAuthHeaders(), today(), today()).getItems()).singleElement()
            .extracting(DayMarkerResponse::getCount).isEqualTo(2);
    }

    @Test
    void testDayMarkerEndpoints_shouldReturn401_whenNoToken() {
        getForBody("/api/day-markers?from=" + today() + "&to=" + today(), null, HttpStatus.UNAUTHORIZED, Void.class);
    }
}
