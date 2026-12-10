package io.mrkuhne.mezo.feature.auth;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.LearningPauseResponse;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

class LearningPauseControllerIT extends ApiIntegrationTest {

    private static final String URI = "/api/auth/learning-pause";

    @Test
    void pauseRoundTrip() {
        HttpHeaders user = registerUser("pause-rt").headers();
        assertThat(getForBody(URI, user, HttpStatus.OK, LearningPauseResponse.class).getPaused()).isFalse();

        LearningPauseResponse on = putForBody(URI, Map.of("duration", "UNTIL_MORNING"), user,
                HttpStatus.OK, LearningPauseResponse.class);
        assertThat(on.getPaused()).isTrue();
        assertThat(on.getDuration()).isEqualTo(LearningPauseResponse.DurationEnum.UNTIL_MORNING);
        assertThat(on.getPlannedEndAt()).isNotNull();
        assertThat(on.getStartedAt()).isNotNull();
        assertThat(getForBody(URI, user, HttpStatus.OK, LearningPauseResponse.class).getPaused()).isTrue();

        LearningPauseResponse open = putForBody(URI, Map.of("duration", "TODAY"), user,
                HttpStatus.OK, LearningPauseResponse.class);
        assertThat(open.getDuration()).isEqualTo(LearningPauseResponse.DurationEnum.UNTIL_MORNING); // unchanged

        deleteAndExpect(URI, user, HttpStatus.OK);
        assertThat(getForBody(URI, user, HttpStatus.OK, LearningPauseResponse.class).getPaused()).isFalse();
    }

    @Test
    void untilResumed_hasNoPlannedEnd_andPausesAreIsolatedPerUser() {
        HttpHeaders a = registerUser("pause-a").headers();
        HttpHeaders b = registerUser("pause-b").headers();
        LearningPauseResponse on = putForBody(URI, Map.of("duration", "UNTIL_RESUMED"), a,
                HttpStatus.OK, LearningPauseResponse.class);
        assertThat(on.getPlannedEndAt()).isNull();
        assertThat(getForBody(URI, b, HttpStatus.OK, LearningPauseResponse.class).getPaused()).isFalse();
    }

    @Test
    void unknownDuration_is400_andUnauthenticated_is401() {
        HttpHeaders user = registerUser("pause-bad").headers();
        String body = putForBody(URI, Map.of("duration", "FOREVER"), user, HttpStatus.BAD_REQUEST, String.class);
        assertHasFieldError(body, "duration", "VALIDATION_INVALID_VALUE");
        getForBody(URI, new HttpHeaders(), HttpStatus.UNAUTHORIZED, String.class);
    }
}
