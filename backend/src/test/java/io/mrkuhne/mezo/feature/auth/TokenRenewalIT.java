package io.mrkuhne.mezo.feature.auth;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;

/** mezo-r36n9.381: a login in use never runs out — an old token gets a fresh one back on any authenticated call. */
class TokenRenewalIT extends ApiIntegrationTest {

    @Autowired private JwtEncoder jwtEncoder;
    @Autowired private JwtDecoder jwtDecoder;
    @Autowired private AppUserRepository appUserRepository;

    private HttpHeaders bearer(Instant issuedAt) {
        UUID ownerId = appUserRepository.findByEmail("owner@mezo.local").orElseThrow().getId();
        JwtClaimsSet claims = JwtClaimsSet.builder().subject(ownerId.toString()).issuedAt(issuedAt)
            .expiresAt(issuedAt.plus(Duration.ofDays(30))).claim("email", "owner@mezo.local").build();
        String token = jwtEncoder.encode(JwtEncoderParameters.from(JwsHeader.with(MacAlgorithm.HS256).build(), claims))
            .getTokenValue();
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(token);
        return headers;
    }

    @Test
    void testOldToken_getsAFreshThirtyDayTokenBack() {
        ResponseEntity<String> response = exchangeForResponse(HttpMethod.GET, "/api/auth/me", null,
            bearer(Instant.now().minus(Duration.ofDays(20))));

        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.OK);
        String fresh = response.getHeaders().getFirst("X-Mezo-Token");
        assertThat(fresh).isNotBlank();
        var decoded = jwtDecoder.decode(fresh);
        assertThat(decoded.getSubject()).isEqualTo(
            appUserRepository.findByEmail("owner@mezo.local").orElseThrow().getId().toString());
        assertThat(decoded.getExpiresAt()).isAfter(Instant.now().plus(Duration.ofDays(29)));
        // the fresh token works on its own
        HttpHeaders again = new HttpHeaders();
        again.setBearerAuth(fresh);
        assertThat(exchangeForResponse(HttpMethod.GET, "/api/auth/me", null, again).getStatusCode()).isEqualTo(HttpStatus.OK);
    }

    @Test
    void testFreshToken_getsNoNewOne() {
        ResponseEntity<String> response = exchangeForResponse(HttpMethod.GET, "/api/auth/me", null,
            bearer(Instant.now().minus(Duration.ofHours(2))));
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(response.getHeaders().getFirst("X-Mezo-Token")).isNull();
    }

    @Test
    void testExpiredToken_isStillRejected() {
        ResponseEntity<String> response = exchangeForResponse(HttpMethod.GET, "/api/auth/me", null,
            bearer(Instant.now().minus(Duration.ofDays(31))));
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(response.getHeaders().getFirst("X-Mezo-Token")).isNull();
    }
}
