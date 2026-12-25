package io.mrkuhne.mezo.feature.companion.memory.controller;

import io.mrkuhne.mezo.api.controller.MemoryHealthApi;
import io.mrkuhne.mezo.api.dto.MemoryHealthStatusResponse;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryHealthProperties;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthReport;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthStatus;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryHealthService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.ZoneOffset;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): the newest stored memory health check, for the watcher outside the cluster
 * ({@code .github/workflows/memory-watch.yml}). No user token: the caller proves itself with the shared secret
 * {@code mezo.companion.memory-health.token}, compared in constant time. The answer is a status, a time and signal
 * keys — the repository the watcher runs in is public, so nothing personal may ever be added here.
 *
 * <p>Everything that is not „here is a check” is the same 404: switched off, no token configured, a missing or wrong
 * token, no check yet. A caller without the secret learns nothing, not even whether the check exists.
 */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryHealthController implements MemoryHealthApi {

    private final ObjectProvider<MemoryHealthService> health;
    private final MemoryHealthProperties properties;

    @Override
    public MemoryHealthStatusResponse getMemoryHealthStatus(String xMemoryHealthToken) {
        MemoryHealthService service = health.getIfAvailable();
        if (service == null || !tokenMatches(xMemoryHealthToken)) {
            throw notFound();
        }
        MemoryHealthReport report = service.latest().orElseThrow(MemoryHealthController::notFound);
        return new MemoryHealthStatusResponse()
                .status(report.status().key())
                .checkedAt(report.checkedAt().atOffset(ZoneOffset.UTC))
                .red(report.fired(MemoryHealthStatus.RED))
                .yellow(report.fired(MemoryHealthStatus.YELLOW));
    }

    private boolean tokenMatches(String given) {
        String expected = properties.token();
        if (expected == null || expected.isBlank() || given == null) {
            return false;
        }
        return MessageDigest.isEqual(
                expected.getBytes(StandardCharsets.UTF_8), given.getBytes(StandardCharsets.UTF_8));
    }

    private static SystemRuntimeErrorException notFound() {
        return new SystemRuntimeErrorException(SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
    }
}
