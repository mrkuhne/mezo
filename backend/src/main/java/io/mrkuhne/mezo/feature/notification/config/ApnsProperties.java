package io.mrkuhne.mezo.feature.notification.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Apple push (token auth, mezo-r36n9.303 Task 9). {@code keyPem} is the {@code .p8} key's PEM text from the
 * {@code mezo-apns} Kubernetes secret; with {@code enabled=false} (default) nothing is ever sent. The topic is each
 * device's own bundle id and the host follows each device's environment (sandbox / production).
 */
@ConfigurationProperties(prefix = "mezo.apns")
public record ApnsProperties(boolean enabled, String keyId, String teamId, String keyPem) {

    public boolean configured() {
        return enabled && notBlank(keyId) && notBlank(teamId) && notBlank(keyPem);
    }

    private static boolean notBlank(String s) {
        return s != null && !s.isBlank();
    }
}
