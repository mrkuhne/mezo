package io.mrkuhne.mezo.feature.companion.service.portrait;

import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.Optional;

/**
 * When the stored portrait is regenerated on read. First read: at once. Same input: never. Changed
 * input: at once if a fact the portrait was built from is now missing or edited (the owner's own fix,
 * mute or forget must show immediately), otherwise — only additions or people changes — at most once a
 * day.
 */
public final class PortraitRefreshRule {

    public static final Duration MIN_AGE = Duration.ofHours(24);

    private PortraitRefreshRule() {}

    public record Stored(String fingerprint, Map<String, String> digest, Instant generatedAt) {}

    public static boolean shouldRegenerate(Optional<Stored> stored, String fingerprint,
                                           Map<String, String> digest, Instant now) {
        if (stored.isEmpty()) {
            return true;
        }
        Stored s = stored.get();
        if (s.fingerprint().equals(fingerprint)) {
            return false;
        }
        boolean removedOrEdited = s.digest().entrySet().stream()
                .anyMatch(e -> !e.getValue().equals(digest.get(e.getKey())));
        if (removedOrEdited) {
            return true;
        }
        return !s.generatedAt().plus(MIN_AGE).isAfter(now);
    }
}
