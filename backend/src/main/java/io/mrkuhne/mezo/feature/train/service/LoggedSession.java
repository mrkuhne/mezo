package io.mrkuhne.mezo.feature.train.service;

import java.time.Instant;
import java.util.UUID;

/**
 * A session the owner logged in train, flattened for read-only consumers that do not own the
 * train model (the wearable workout reconciler, Boop's day load). {@code start}/{@code end} are
 * null when the log carries no trustworthy time (a sport without a clock time; a gym session
 * with no finish, no active seconds and no estimate); {@code minutes} is always a best-effort
 * duration (0 when unknown). {@code rpe} is the session's effort on 1–10 (Boop Terhelés, mezo-r36n9.288.2): a
 * sport log's own RPE; for a gym instance {@code 10 − mean RIR} of its working sets, clamped 5–10; null when
 * the log carries neither.
 */
public record LoggedSession(Kind kind, UUID id, String sport, Instant start, Instant end, int minutes, Integer kcal,
                            Double rpe) {

    public enum Kind { GYM, SPORT }

    /** Without an effort value. */
    public LoggedSession(Kind kind, UUID id, String sport, Instant start, Instant end, int minutes, Integer kcal) {
        this(kind, id, sport, start, end, minutes, kcal, null);
    }

    /** The same session carrying an effort value. */
    public LoggedSession withRpe(Double value) {
        return new LoggedSession(kind, id, sport, start, end, minutes, kcal, value);
    }
}
