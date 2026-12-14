package io.mrkuhne.mezo.feature.companion.service;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * mezo-r36n9.453: whether simple chat requests may take the cheap path ({@link FastPathClassifier}), and the hard
 * deadline of that one-word verdict — past it the turn stays adaptive instead of waiting on a slow provider.
 */
@ConfigurationProperties(prefix = "mezo.companion.conversation.fast-path")
public record FastPathProperties(boolean enabled, Duration timeout) {

    public FastPathProperties {
        timeout = timeout == null || timeout.isNegative() || timeout.isZero() ? Duration.ofSeconds(3) : timeout;
    }
}
