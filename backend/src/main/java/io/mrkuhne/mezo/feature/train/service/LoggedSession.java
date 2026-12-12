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
 * the log carries neither. {@code sets} is a gym instance's working-set count (mezo-r36n9.288.20), null for sport.
 */
public record LoggedSession(Kind kind, UUID id, String sport, Instant start, Instant end, int minutes, Integer kcal,
                            Double rpe, Integer sets) {

    public enum Kind { GYM, SPORT }

    /** Without an effort value. */
    public LoggedSession(Kind kind, UUID id, String sport, Instant start, Instant end, int minutes, Integer kcal) {
        this(kind, id, sport, start, end, minutes, kcal, null, null);
    }

    /** Without a set count. */
    public LoggedSession(Kind kind, UUID id, String sport, Instant start, Instant end, int minutes, Integer kcal,
                         Double rpe) {
        this(kind, id, sport, start, end, minutes, kcal, rpe, null);
    }

    /** The same session carrying its effort and working-set count. */
    public LoggedSession withEffort(Double rpeValue, Integer setCount) {
        return new LoggedSession(kind, id, sport, start, end, minutes, kcal, rpeValue, setCount);
    }
}
