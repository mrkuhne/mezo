package io.mrkuhne.mezo.feature.atlas.living;

import static io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.DAY;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasLivingState;
import io.mrkuhne.mezo.feature.atlas.living.AtlasLivingClockConfig.MutableClock;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/** GET /api/atlas/living-state over HTTP: the generated contract, authentication and isolation. */
@Import(AtlasLivingClockConfig.class)
class AtlasLivingApiIT extends ApiIntegrationTest {

    @Autowired private MutableClock clock;
    @Autowired private TrainPopulator trainPopulator;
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
    void testGetLivingState_shouldReturnTheState_whenTheOwnerAsks() {
        HttpHeaders auth = ownerAuthHeaders();
        trainPopulator.createSportEvent(ownerId(), DAY, "09:30", 60);
        clock.set(DAY, 8, 30);

        AtlasLivingState s = getForBody("/api/atlas/living-state", auth, HttpStatus.OK, AtlasLivingState.class);

        assertThat(s.getSchemaVersion()).isEqualTo(1);
        assertThat(s.getDate()).isEqualTo(DAY);
        assertThat(s.getActivityPhase()).isEqualTo("pre_workout");
        assertThat(s.getPrimaryContext()).isEqualTo("workout_soon");
        assertThat(s.getNextEvent().getKind()).isEqualTo("workout");
        assertThat(s.getNextEvent().getMinutesUntil()).isEqualTo(60);
        assertThat(s.getValidUntil()).isAfter(s.getUpdatedAt());
        assertThat(s.getUncertainty().getLevel()).isNotBlank();
        assertThat(s.getProgress().getPlanned()).isGreaterThanOrEqualTo(1);
    }

    @Test
    void testGetLivingState_shouldReturnThePastDay_whenADateIsGiven() {
        HttpHeaders auth = ownerAuthHeaders();
        clock.set(DAY, 15, 0);

        AtlasLivingState s = getForBody("/api/atlas/living-state?date=" + DAY.minusDays(1), auth, HttpStatus.OK,
            AtlasLivingState.class);

        assertThat(s.getDate()).isEqualTo(DAY.minusDays(1));
        assertThat(s.getActivityPhase()).isEqualTo("idle");
        assertThat(s.getNextEvent()).isNull();
    }

    @Test
    void testGetLivingState_shouldReturn400_whenTheDateIsInTheFutureOrMalformed() {
        HttpHeaders auth = ownerAuthHeaders();
        clock.set(DAY, 9, 0);

        getForBody("/api/atlas/living-state?date=" + DAY.plusDays(1), auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/living-state?date=not-a-date", auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testGetLivingState_shouldReturn401_whenThereIsNoToken() {
        getForBody("/api/atlas/living-state", new HttpHeaders(), HttpStatus.UNAUTHORIZED, String.class);
    }

    @Test
    void testGetLivingState_shouldShowOnlyTheCallersData_whenAnotherUserHasAWorkout() {
        HttpHeaders auth = ownerAuthHeaders();
        trainPopulator.createSportEvent(ownerId(), DAY, "09:30", 60);
        RegisteredUser other = registerUser("living-b");
        clock.set(DAY, 8, 30);

        AtlasLivingState mine = getForBody("/api/atlas/living-state", auth, HttpStatus.OK, AtlasLivingState.class);
        AtlasLivingState theirs = getForBody("/api/atlas/living-state", other.headers(), HttpStatus.OK, AtlasLivingState.class);

        assertThat(mine.getActivityPhase()).isEqualTo("pre_workout");
        assertThat(theirs.getActivityPhase()).isEqualTo("rest_day");
    }
}
