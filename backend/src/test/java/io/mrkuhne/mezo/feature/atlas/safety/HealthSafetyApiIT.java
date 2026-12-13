package io.mrkuhne.mezo.feature.atlas.safety;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasSafetyCheck;
import io.mrkuhne.mezo.api.dto.AtlasSafetyCheckRequest;
import io.mrkuhne.mezo.feature.atlas.agent.AtlasAgentTest;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

/** POST /api/atlas/safety/check: the same guard, read-only. */
@AtlasAgentTest
class HealthSafetyApiIT extends ApiIntegrationTest {

    private static final String URL = "/api/atlas/safety/check";

    private static AtlasSafetyCheckRequest request(String type, Map<String, Object> payload) {
        return new AtlasSafetyCheckRequest().actionType(type).payload(payload);
    }

    @Test
    void testCheck_shouldAllowRefuseAndAskForConfirmation() {
        RegisteredUser user = registerUser("Safety A");

        AtlasSafetyCheck ok = postForBody(URL, request("water", Map.of("amountMl", 250)), user.headers(), HttpStatus.OK, AtlasSafetyCheck.class);
        assertThat(ok.getAllowed()).isTrue();
        assertThat(ok.getConfirmationRequired()).isFalse();
        assertThat(ok.getReasons()).isEmpty();

        AtlasSafetyCheck confirm = postForBody(URL, request("sport", Map.of("durationMin", 400)), user.headers(), HttpStatus.OK,
            AtlasSafetyCheck.class);
        assertThat(confirm.getAllowed()).isTrue();
        assertThat(confirm.getConfirmationRequired()).isTrue();
        assertThat(confirm.getReasons()).singleElement().satisfies(r -> {
            assertThat(r.getCode()).isEqualTo("ATLAS_SAFETY_DURATION_CAP");
            assertThat(r.getKind()).isEqualTo("needs_confirmation");
            assertThat(r.getField()).isEqualTo("durationMin");
            assertThat(r.getMessage()).contains("400");
        });

        AtlasSafetyCheck refused = postForBody(URL, request("sport_event", Map.of("durationMin", 400)), user.headers(), HttpStatus.OK,
            AtlasSafetyCheck.class);
        assertThat(refused.getAllowed()).isFalse();
        assertThat(refused.getConfirmationRequired()).isFalse();
        assertThat(refused.getReasons().getFirst().getKind()).isEqualTo("blocked");
    }

    @Test
    void testCheck_shouldBeBadRequest_whenTheTypeOrPayloadIsMissingOrMalformed() {
        RegisteredUser user = registerUser("Safety B");
        postForBody(URL, request("Rossz Típus!", Map.of()), user.headers(), HttpStatus.BAD_REQUEST, String.class);
        postForBody(URL, Map.of("actionType", "water"), user.headers(), HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testCheck_shouldReturn401_withoutAToken() {
        ResponseEntity<String> response = exchangeForResponse(HttpMethod.POST, URL, request("water", Map.of()), null);
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
    }
}
