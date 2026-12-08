package io.mrkuhne.mezo.feature.notification.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.notification.config.ApnsProperties;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.Signature;
import java.security.spec.ECGenParameterSpec;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** APNs token-auth request shape (mezo-r36n9.303 Task 9) against a stubbed {@link HttpClient}. */
class ApnsSenderTest {

    private KeyPair keys;
    private String pem;
    private HttpClient http;
    private final AtomicReference<HttpRequest> sent = new AtomicReference<>();

    @BeforeEach
    @SuppressWarnings("unchecked")
    void setUp() throws Exception {
        KeyPairGenerator gen = KeyPairGenerator.getInstance("EC");
        gen.initialize(new ECGenParameterSpec("secp256r1"));
        keys = gen.generateKeyPair();
        pem = "-----BEGIN PRIVATE KEY-----\n"
                + Base64.getMimeEncoder().encodeToString(keys.getPrivate().getEncoded())
                + "\n-----END PRIVATE KEY-----\n";
        http = mock(HttpClient.class);
        HttpResponse<String> ok = mock(HttpResponse.class);
        when(ok.statusCode()).thenReturn(200);
        when(http.send(any(HttpRequest.class), any(HttpResponse.BodyHandler.class))).thenAnswer(inv -> {
            sent.set(inv.getArgument(0));
            return ok;
        });
    }

    private ApnsSender sender(Instant now) {
        return new ApnsSender(new ApnsProperties(true, "KEY123", "TEAM456", pem), http,
                Clock.fixed(now, ZoneOffset.UTC));
    }

    @Test
    void providerToken_isEs256WithKidIssAndIat_andVerifies() throws Exception {
        Instant now = Instant.parse("2026-12-08T10:00:00Z");
        String jwt = sender(now).providerToken();

        String[] parts = jwt.split("\\.");
        Base64.Decoder d = Base64.getUrlDecoder();
        assertThat(new String(d.decode(parts[0]), StandardCharsets.UTF_8))
                .isEqualTo("{\"alg\":\"ES256\",\"kid\":\"KEY123\"}");
        assertThat(new String(d.decode(parts[1]), StandardCharsets.UTF_8))
                .isEqualTo("{\"iss\":\"TEAM456\",\"iat\":" + now.getEpochSecond() + "}");
        Signature verify = Signature.getInstance("SHA256withECDSAinP1363Format");
        verify.initVerify(keys.getPublic());
        verify.update((parts[0] + "." + parts[1]).getBytes(StandardCharsets.US_ASCII));
        assertThat(verify.verify(d.decode(parts[2]))).isTrue();
    }

    @Test
    void providerToken_isReusedWithin50Minutes() throws Exception {
        ApnsSender s = sender(Instant.parse("2026-12-08T10:00:00Z"));
        assertThat(s.providerToken()).isEqualTo(s.providerToken());
    }

    @Test
    void send_postsToDevicePath_withTopicAndAlertPushType() throws Exception {
        ApnsSender.Result result = sender(Instant.now()).send("abc123", "sandbox", "io.mrkuhne.boop", "{}");

        assertThat(result.ok()).isTrue();
        HttpRequest req = sent.get();
        assertThat(req.uri().toString()).isEqualTo("https://api.sandbox.push.apple.com/3/device/abc123");
        assertThat(req.headers().firstValue("apns-topic")).contains("io.mrkuhne.boop");
        assertThat(req.headers().firstValue("apns-push-type")).contains("alert");
        assertThat(req.headers().firstValue("authorization")).hasValueSatisfying(v -> assertThat(v).startsWith("bearer "));
    }

    @Test
    void send_production_usesProductionHost() throws Exception {
        sender(Instant.now()).send("abc", "production", "io.mrkuhne.boop", "{}");
        assertThat(sent.get().uri().getHost()).isEqualTo("api.push.apple.com");
    }

    @Test
    void title_usesTheRightArticle() {
        assertThat(MealDraftReadyPushAdapter.title("breakfast")).isEqualTo("Kész a reggeli naplózása");
        assertThat(MealDraftReadyPushAdapter.title("lunch")).isEqualTo("Kész az ebéd naplózása");
    }
}
