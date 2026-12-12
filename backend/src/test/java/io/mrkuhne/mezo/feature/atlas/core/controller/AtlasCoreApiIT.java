package io.mrkuhne.mezo.feature.atlas.core.controller;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasEvent;
import io.mrkuhne.mezo.api.dto.AtlasEventPage;
import io.mrkuhne.mezo.api.dto.AtlasInferenceCounter;
import io.mrkuhne.mezo.api.dto.AtlasInferenceStatsView;
import io.mrkuhne.mezo.feature.atlas.core.config.AtlasTaskClass;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.time.Instant;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

/** HTTP round-trips through the generated AtlasCoreApi. */
class AtlasCoreApiIT extends ApiIntegrationTest {

    private static final Instant T0 = Instant.parse("2026-12-10T08:00:00Z");

    @Autowired private AtlasEventService events;
    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;

    private UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    private UUID seed(UUID owner, int minutes, String key) {
        return events.record(owner, AtlasEventService.WORKOUT_FINISHED, "workout", UUID.randomUUID(),
            T0.plusSeconds(minutes * 60L), Map.of("minutes", minutes), key).orElseThrow();
    }

    @Test
    void testListEvents_shouldPageOldestFirstWithACursor() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seed(owner, 30, "c");
        seed(owner, 10, "a");
        seed(owner, 20, "b");

        AtlasEventPage first = getForBody("/api/atlas/events?limit=2", auth, HttpStatus.OK, AtlasEventPage.class);
        assertThat(first.getEvents()).hasSize(2);
        assertThat(first.getEvents().get(0).getPayload()).containsEntry("minutes", 10);
        assertThat(first.getEvents().get(1).getPayload()).containsEntry("minutes", 20);
        assertThat(first.getNextAfter().toInstant()).isEqualTo(T0.plusSeconds(20 * 60L));
        assertThat(first.getEvents().getFirst().getType()).isEqualTo("workout_finished");
        assertThat(first.getEvents().getFirst().getSeenAt()).isNull();

        AtlasEventPage second = getForBody("/api/atlas/events?limit=2&after=" + first.getNextAfter().toInstant(),
            auth, HttpStatus.OK, AtlasEventPage.class);
        assertThat(second.getEvents()).hasSize(1);
        assertThat(second.getEvents().getFirst().getPayload()).containsEntry("minutes", 30);

        AtlasEventPage empty = getForBody("/api/atlas/events?after=" + second.getNextAfter().toInstant(),
            auth, HttpStatus.OK, AtlasEventPage.class);
        assertThat(empty.getEvents()).isEmpty();
        assertThat(empty.getNextAfter()).isNull();
    }

    @Test
    void testListEvents_shouldReturn400_whenLimitOutOfRange() {
        HttpHeaders auth = ownerAuthHeaders();

        getForBody("/api/atlas/events?limit=0", auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/events?limit=101", auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testMarkSeen_shouldReturn204AndShowTheSeenTime() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID id = seed(ownerId(), 10, "a");

        exchangeForBody(HttpMethod.POST, "/api/atlas/events/" + id + "/seen", null, auth, HttpStatus.NO_CONTENT, String.class);
        exchangeForBody(HttpMethod.POST, "/api/atlas/events/" + id + "/seen", null, auth, HttpStatus.NO_CONTENT, String.class);

        AtlasEvent event = getForBody("/api/atlas/events", auth, HttpStatus.OK, AtlasEventPage.class).getEvents().getFirst();
        assertThat(event.getId()).isEqualTo(id);
        assertThat(event.getSeenAt()).isNotNull();
    }

    @Test
    void testEvents_shouldBeIsolatedPerUser_andAForeignEventIs404() {
        UUID id = seed(ownerId(), 10, "a");
        RegisteredUser other = registerUser("Atlas B");

        assertThat(getForBody("/api/atlas/events", other.headers(), HttpStatus.OK, AtlasEventPage.class).getEvents()).isEmpty();
        String body = exchangeForBody(HttpMethod.POST, "/api/atlas/events/" + id + "/seen", null, other.headers(),
            HttpStatus.NOT_FOUND, String.class);
        assertHasRequestError(body, "ATLAS_EVENT_NOT_FOUND");
        exchangeForBody(HttpMethod.POST, "/api/atlas/events/" + UUID.randomUUID() + "/seen", null, ownerAuthHeaders(),
            HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testEndpoints_shouldReturn401_withoutAToken() {
        for (ResponseEntity<String> response : new ResponseEntity[] {
            exchangeForResponse(HttpMethod.GET, "/api/atlas/events", null, null),
            exchangeForResponse(HttpMethod.POST, "/api/atlas/events/" + UUID.randomUUID() + "/seen", null, null),
            exchangeForResponse(HttpMethod.GET, "/api/atlas/inference-stats", null, null)}) {
            assertThat(response.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        }
    }

    @Test
    void testInferenceStats_shouldBeOwnerOnly() {
        AtlasInferenceStatsView stats = getForBody("/api/atlas/inference-stats", ownerAuthHeaders(), HttpStatus.OK,
            AtlasInferenceStatsView.class);

        assertThat(stats.getCounters()).extracting(AtlasInferenceCounter::getTaskClass)
            .containsExactlyInAnyOrder(java.util.Arrays.stream(AtlasTaskClass.values()).map(Enum::name).toArray(String[]::new));
        assertThat(stats.getRepairLaps()).isNotNegative();
        getForBody("/api/atlas/inference-stats", registerUser("Atlas C").headers(), HttpStatus.FORBIDDEN, String.class);
    }
}
