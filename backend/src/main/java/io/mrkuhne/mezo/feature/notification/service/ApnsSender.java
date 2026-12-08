package io.mrkuhne.mezo.feature.notification.service;

import io.mrkuhne.mezo.feature.notification.config.ApnsProperties;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.PrivateKey;
import java.security.Signature;
import java.security.spec.PKCS8EncodedKeySpec;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

/**
 * Sends one alert push through APNs (mezo-r36n9.303 Task 9): HTTP/2 to {@code api.push.apple.com} or
 * {@code api.sandbox.push.apple.com}, authenticated with an ES256 provider token signed by the {@code .p8} key and
 * reused for 50 minutes (Apple refuses tokens older than an hour and throttles fresher-than-20-minute ones).
 */
@Slf4j
@Component
public class ApnsSender {

    static final Duration TOKEN_TTL = Duration.ofMinutes(50);
    static final String PRODUCTION_HOST = "https://api.push.apple.com";
    static final String SANDBOX_HOST = "https://api.sandbox.push.apple.com";

    /** What APNs answered; {@code deviceGone} = the token will never work again (unregistered / bad token). */
    public record Result(int status, String reason) {
        public boolean ok() {
            return status == 200;
        }

        public boolean deviceGone() {
            return status == 410 || "BadDeviceToken".equals(reason) || "Unregistered".equals(reason)
                    || "DeviceTokenNotForTopic".equals(reason);
        }
    }

    private final ApnsProperties props;
    private final HttpClient http;
    private final Clock clock;
    private String cachedJwt;
    private Instant cachedAt = Instant.EPOCH;

    @Autowired
    public ApnsSender(ApnsProperties props) {
        this(props, HttpClient.newBuilder().version(HttpClient.Version.HTTP_2)
                .connectTimeout(Duration.ofSeconds(10)).build(), Clock.systemUTC());
    }

    ApnsSender(ApnsProperties props, HttpClient http, Clock clock) {
        this.props = props;
        this.http = http;
        this.clock = clock;
    }

    public boolean enabled() {
        return props.configured();
    }

    /** Sends {@code payloadJson} to one device; never throws for an APNs refusal, only returns it. */
    public Result send(String deviceToken, String environment, String topic, String payloadJson) throws Exception {
        String host = "production".equals(environment) ? PRODUCTION_HOST : SANDBOX_HOST;
        HttpRequest request = HttpRequest.newBuilder(URI.create(host + "/3/device/" + deviceToken))
                .timeout(Duration.ofSeconds(15))
                .header("authorization", "bearer " + providerToken())
                .header("apns-topic", topic)
                .header("apns-push-type", "alert")
                .header("apns-priority", "10")
                .POST(HttpRequest.BodyPublishers.ofString(payloadJson, StandardCharsets.UTF_8))
                .build();
        HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
        String reason = null;
        if (response.statusCode() != 200 && response.body() != null) {
            var m = java.util.regex.Pattern.compile("\"reason\"\\s*:\\s*\"([^\"]+)\"").matcher(response.body());
            reason = m.find() ? m.group(1) : null;
        }
        return new Result(response.statusCode(), reason);
    }

    synchronized String providerToken() throws Exception {
        Instant now = clock.instant();
        if (cachedJwt != null && now.isBefore(cachedAt.plus(TOKEN_TTL))) {
            return cachedJwt;
        }
        Base64.Encoder b64 = Base64.getUrlEncoder().withoutPadding();
        String header = b64.encodeToString(("{\"alg\":\"ES256\",\"kid\":\"" + props.keyId() + "\"}")
                .getBytes(StandardCharsets.UTF_8));
        String claims = b64.encodeToString(("{\"iss\":\"" + props.teamId() + "\",\"iat\":" + now.getEpochSecond() + "}")
                .getBytes(StandardCharsets.UTF_8));
        String signingInput = header + "." + claims;
        Signature es256 = Signature.getInstance("SHA256withECDSAinP1363Format");
        es256.initSign(privateKey(props.keyPem()));
        es256.update(signingInput.getBytes(StandardCharsets.US_ASCII));
        cachedJwt = signingInput + "." + b64.encodeToString(es256.sign());
        cachedAt = now;
        return cachedJwt;
    }

    static PrivateKey privateKey(String pem) throws Exception {
        String body = pem.replace("-----BEGIN PRIVATE KEY-----", "").replace("-----END PRIVATE KEY-----", "")
                .replaceAll("\\s", "");
        return KeyFactory.getInstance("EC").generatePrivate(new PKCS8EncodedKeySpec(Base64.getDecoder().decode(body)));
    }
}
