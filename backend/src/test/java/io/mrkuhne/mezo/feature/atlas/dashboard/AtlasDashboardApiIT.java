package io.mrkuhne.mezo.feature.atlas.dashboard;

import static io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.DAY;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDashboardDecision;
import io.mrkuhne.mezo.api.dto.AtlasDashboardPreference;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig;
import io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.MutableClock;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/** The dashboard endpoints over HTTP: decision, preference round trip, authentication and isolation. */
@Import(AtlasLivingClockConfig.class)
class AtlasDashboardApiIT extends ApiIntegrationTest {

    @Autowired private MutableClock clock;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private AtlasEventService events;
    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;

    @AfterEach
    void resetClock() {
        clock.reset();
    }

    private UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    @Test
    void testGetDecision_shouldReturnTheDecisionWithItsRationale_whenTheOwnerAsks() {
        HttpHeaders auth = ownerAuthHeaders();
        trainPopulator.createSportEvent(ownerId(), DAY, "09:30", 60);
        clock.set(DAY, 8, 30);

        AtlasDashboardDecision d = getForBody("/api/atlas/dashboard-decision", auth, HttpStatus.OK, AtlasDashboardDecision.class);

        assertThat(d.getSchemaVersion()).isEqualTo(1);
        assertThat(d.getDecisionVersion()).isEqualTo(1);
        assertThat(d.getDecisionId()).isNotBlank();
        assertThat(d.getModules()).hasSize(8);
        assertThat(d.getSectionOrder()).hasSize(8);
        assertThat(d.getHighlightedModules()).containsExactly("day");
        assertThat(d.getPrimaryCta().getKind()).isEqualTo("start_workout");
        assertThat(d.getRationale()).isNotEmpty();
        assertThat(d.getExpiresAt()).isAfter(d.getComputedAt());
    }

    @Test
    void testPreference_shouldRoundTripAndSwitchThePersonalisationOff() {
        HttpHeaders auth = ownerAuthHeaders();
        trainPopulator.createSportEvent(ownerId(), DAY, "09:30", 60);
        clock.set(DAY, 8, 30);

        assertThat(getForBody("/api/atlas/dashboard-preference", auth, HttpStatus.OK, AtlasDashboardPreference.class)
            .getPersonalised()).isTrue();

        AtlasDashboardPreference stored = putForBody("/api/atlas/dashboard-preference",
            new AtlasDashboardPreference().personalised(false), auth, HttpStatus.OK, AtlasDashboardPreference.class);
        assertThat(stored.getPersonalised()).isFalse();
        assertThat(getForBody("/api/atlas/dashboard-preference", auth, HttpStatus.OK, AtlasDashboardPreference.class)
            .getPersonalised()).isFalse();

        AtlasDashboardDecision off = getForBody("/api/atlas/dashboard-decision", auth, HttpStatus.OK, AtlasDashboardDecision.class);
        assertThat(off.getPersonalised()).isFalse();
        assertThat(off.getHighlightedModules()).isEmpty();
        assertThat(off.getPrimaryCta()).isNull();
        assertThat(off.getRationale()).extracting(r -> r.getCode()).containsExactly("personalisation_off");

        putForBody("/api/atlas/dashboard-preference", new AtlasDashboardPreference().personalised(true), auth,
            HttpStatus.OK, AtlasDashboardPreference.class);
        assertThat(getForBody("/api/atlas/dashboard-decision", auth, HttpStatus.OK, AtlasDashboardDecision.class)
            .getPersonalised()).isTrue();
    }

    @Test
    void testPutPreference_shouldReturn400_whenTheBodyIsMissingTheFlag() {
        HttpHeaders auth = ownerAuthHeaders();

        putForBody("/api/atlas/dashboard-preference", Map.of(), auth, HttpStatus.BAD_REQUEST, String.class);
        putForBody("/api/atlas/dashboard-preference", Map.of("personalised", "maybe"), auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testGetDecision_shouldReturn400_whenTheDateIsInTheFutureOrMalformed() {
        HttpHeaders auth = ownerAuthHeaders();
        clock.set(DAY, 9, 0);

        getForBody("/api/atlas/dashboard-decision?date=" + DAY.plusDays(1), auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/dashboard-decision?date=2026-13-45", auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testEndpoints_shouldReturn401_whenThereIsNoToken() {
        getForBody("/api/atlas/dashboard-decision", new HttpHeaders(), HttpStatus.UNAUTHORIZED, String.class);
        getForBody("/api/atlas/dashboard-preference", new HttpHeaders(), HttpStatus.UNAUTHORIZED, String.class);
        putForBody("/api/atlas/dashboard-preference", new AtlasDashboardPreference().personalised(false), new HttpHeaders(),
            HttpStatus.UNAUTHORIZED, String.class);
    }

    @Test
    void testEndpoints_shouldKeepEachUsersPreferenceAndEventsApart() {
        HttpHeaders auth = ownerAuthHeaders();
        RegisteredUser other = registerUser("dash-b");
        events.record(ownerId(), AtlasEventService.DISCOVERY_NEW, "discovery", UUID.randomUUID(), null, null, "api-d");
        putForBody("/api/atlas/dashboard-preference", new AtlasDashboardPreference().personalised(false), auth,
            HttpStatus.OK, AtlasDashboardPreference.class);
        clock.set(DAY, 11, 20);

        assertThat(getForBody("/api/atlas/dashboard-preference", other.headers(), HttpStatus.OK, AtlasDashboardPreference.class)
            .getPersonalised()).isTrue();
        AtlasDashboardDecision theirs = getForBody("/api/atlas/dashboard-decision", other.headers(), HttpStatus.OK,
            AtlasDashboardDecision.class);
        assertThat(theirs.getPersonalised()).isTrue();
        assertThat(theirs.getHighlightedModules()).doesNotContain("learning");
    }
}
