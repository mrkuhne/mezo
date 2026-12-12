package io.mrkuhne.mezo.feature.atlas.core.inference;

import java.util.List;
import java.util.Optional;

/** What a structured call came to: {@code VALID} first time, {@code REPAIRED} after a repair lap, {@code INVALID}, {@code UNAVAILABLE}. */
public record AtlasInferenceResult<T>(Status status, T value, int attempts, List<String> violations) {

    public enum Status { VALID, REPAIRED, INVALID, UNAVAILABLE }

    /** The parsed, validated value; present for {@code VALID} and {@code REPAIRED}. */
    public Optional<T> valid() {
        return (status == Status.VALID || status == Status.REPAIRED) ? Optional.ofNullable(value) : Optional.empty();
    }
}
