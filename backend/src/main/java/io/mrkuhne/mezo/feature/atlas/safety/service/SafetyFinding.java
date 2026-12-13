package io.mrkuhne.mezo.feature.atlas.safety.service;

import java.util.List;

/** One thing the guard found: {@code blocked} (harmful to do) or {@code needs_confirmation} (unusual, allowed once confirmed). */
public record SafetyFinding(String code, Kind kind, String field, List<String> args) {

    public enum Kind {
        BLOCKED("blocked"), NEEDS_CONFIRMATION("needs_confirmation");

        private final String wire;

        Kind(String wire) {
            this.wire = wire;
        }

        public String wire() {
            return wire;
        }
    }

    public static SafetyFinding blocked(String code, String field, String... args) {
        return new SafetyFinding(code, Kind.BLOCKED, field, List.of(args));
    }

    public static SafetyFinding confirm(String code, String field, String... args) {
        return new SafetyFinding(code, Kind.NEEDS_CONFIRMATION, field, List.of(args));
    }
}
