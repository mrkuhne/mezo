package io.mrkuhne.mezo.feature.atlas.safety.service;

import java.util.List;

/** What the guard says about one entry. */
public record SafetyVerdict(List<SafetyFinding> findings) {

    public static final SafetyVerdict CLEAR = new SafetyVerdict(List.of());

    public boolean allowed() {
        return findings.stream().noneMatch(f -> f.kind() == SafetyFinding.Kind.BLOCKED);
    }

    public boolean confirmationRequired() {
        return allowed() && findings.stream().anyMatch(f -> f.kind() == SafetyFinding.Kind.NEEDS_CONFIRMATION);
    }
}
