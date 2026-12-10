package io.mrkuhne.mezo.feature.companion.service.portrait;

import io.mrkuhne.mezo.feature.companion.service.portrait.PortraitRefreshRule.Stored;
import org.junit.jupiter.api.Test;

import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;

class PortraitRefreshRuleTest {

    private static final Instant NOW = Instant.parse("2026-12-10T12:00:00Z");
    private static final Map<String, String> DIGEST = Map.of("a", "h1", "b", "h2");

    private static Optional<Stored> stored(Duration age) {
        return Optional.of(new Stored("fp1", DIGEST, NOW.minus(age)));
    }

    @Test
    void noRowGenerates() {
        assertThat(PortraitRefreshRule.shouldRegenerate(Optional.empty(), "fp1", DIGEST, NOW)).isTrue();
    }

    @Test
    void sameFingerprintNever() {
        assertThat(PortraitRefreshRule.shouldRegenerate(stored(Duration.ofDays(30)), "fp1", DIGEST, NOW)).isFalse();
    }

    @Test
    void newFactWithin24hWaits() {
        Map<String, String> more = Map.of("a", "h1", "b", "h2", "c", "h3");
        assertThat(PortraitRefreshRule.shouldRegenerate(stored(Duration.ofHours(23)), "fp2", more, NOW)).isFalse();
    }

    @Test
    void newFactAfter24hGenerates() {
        Map<String, String> more = Map.of("a", "h1", "b", "h2", "c", "h3");
        assertThat(PortraitRefreshRule.shouldRegenerate(stored(Duration.ofHours(25)), "fp2", more, NOW)).isTrue();
    }

    @Test
    void removedFactGeneratesAtOnce() {
        assertThat(PortraitRefreshRule.shouldRegenerate(stored(Duration.ofMinutes(1)), "fp2", Map.of("a", "h1"), NOW))
                .isTrue();
    }

    @Test
    void editedFactGeneratesAtOnce() {
        assertThat(PortraitRefreshRule.shouldRegenerate(stored(Duration.ofMinutes(1)), "fp2",
                Map.of("a", "h1", "b", "CHANGED"), NOW)).isTrue();
    }
}
