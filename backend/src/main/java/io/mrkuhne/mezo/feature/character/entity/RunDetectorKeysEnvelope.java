package io.mrkuhne.mezo.feature.character.entity;

import java.util.List;

/**
 * Distinct detector keys that fired for a {@code character_run} row (Karakter S9 spec §3),
 * wrapped for JSON mapping (never a bare {@code List<String>} — bd hibernate-list-string-json-array-leak).
 *
 * @param seen the signals the experts have answered (mezo-r36n9.585), each as a hash, so that the same day can be
 *             looked at again without asking the same thing; null for a run that did not write it down
 */
public record RunDetectorKeysEnvelope(List<String> keys, List<String> seen) {

    public RunDetectorKeysEnvelope(List<String> keys) {
        this(keys, null);
    }
}
