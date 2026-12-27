package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthFacts;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthFinding;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthSignal;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthStatus;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): the rules of the memory health check, as code and nothing else. Counts and ages, never
 * rates on a handful of events: with a few questions a day a percentage is noise, so every share has a minimum sample.
 * The limits are the first ones (plan 2026-12-25-atlas-phase-5.md §Signals) and are reviewed on two weeks of stored
 * checks.
 */
public final class MemoryHealthRules {

    static final long EMBED_FAILURES = 3;
    static final Duration SYNTHESIS_SILENCE = Duration.ofHours(48);
    static final long PARTIAL_MIN_RECALLS = 10;
    static final double PARTIAL_SHARE = 0.20;
    static final long COLD_EMBED_MIN_SAMPLES = 5;
    static final double COLD_EMBED_P50_MS = 500;
    static final long USED_MIN_ANSWERS = 10;
    static final double USED_SHARE = 0.05;
    static final long ATTRIBUTION_MIN_ANSWERS = 10;
    static final double ATTRIBUTION_FAILED_SHARE = 0.20;
    static final Duration EMBED_QUIET = Duration.ofHours(2);
    static final long UNLABELLED = 5;
    static final long LONG_MESSAGES = 60;
    static final long LONG_CHARS = 70_000;

    private MemoryHealthRules() {
    }

    /** One finding per signal, in catalogue order. */
    public static List<MemoryHealthFinding> evaluate(MemoryHealthFacts f, Instant now) {
        List<MemoryHealthFinding> out = new ArrayList<>();
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.EMBED_CANARY,
                !f.canaryOk() && !f.previousCanaryOk(), f.canaryOk() ? 0 : 1, 0));
        // Recovered = a real call succeeded since, or (a quiet day has no real call) the probe answered twice in a
        // row and the last failure is over two hours old. What those failures lost is still RED on its own signal
        // (vectors_missing, writes_lost), so this only stops a one-minute outage from alarming for 24 hours.
        boolean probeRecovered = f.canaryOk() && f.previousCanaryOk() && f.embedLastFailureAt() != null
                && f.embedLastFailureAt().isBefore(now.minus(EMBED_QUIET));
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.EMBED_ERRORS,
                f.embedFailures() >= EMBED_FAILURES && !f.embedRecovered() && !probeRecovered,
                f.embedFailures(), EMBED_FAILURES));
        out.add(count(MemoryHealthSignal.VECTORS_MISSING, f.vectorsMissing(), 1));
        out.add(count(MemoryHealthSignal.WRITES_LOST, f.writesLost(), 1));
        out.add(count(MemoryHealthSignal.JOBS_DEAD, f.jobsDead(), 1));

        Double silentHours = f.synthesisLastDone() == null ? null
                : Duration.between(f.synthesisLastDone(), now).toMinutes() / 60.0;
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.BACKGROUND_SILENT,
                f.synthesisOn() && silentHours != null && silentHours > SYNTHESIS_SILENCE.toHours(),
                silentHours, SYNTHESIS_SILENCE.toHours()));
        boolean mismatch = f.servedVersion() == null || !f.servedVersion().equals(f.measuredVersion());
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.GENERATION_MISMATCH, mismatch, mismatch ? 1 : 0, 0));

        Double partial = share(f.recallsPartial(), f.recalls());
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.RETRIEVAL_PARTIAL,
                f.recalls() >= PARTIAL_MIN_RECALLS && partial != null && partial > PARTIAL_SHARE,
                partial, PARTIAL_SHARE));
        out.add(count(MemoryHealthSignal.RETRIEVAL_FALLBACK, f.fallbacks(), 1));
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.RECALL_EMBED_SLOW,
                f.coldEmbedSamples() >= COLD_EMBED_MIN_SAMPLES && f.coldEmbedP50Ms() != null
                        && f.coldEmbedP50Ms() > COLD_EMBED_P50_MS,
                f.coldEmbedP50Ms(), COLD_EMBED_P50_MS));
        Double usedShare = share(f.used(), f.shown());
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.USED_SHARE,
                f.attributed() >= USED_MIN_ANSWERS && usedShare != null && usedShare < USED_SHARE,
                usedShare, USED_SHARE));
        long checks = f.attributed() + f.attributionFailed();
        Double failedShare = share(f.attributionFailed(), checks);
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.ATTRIBUTION_FAILED,
                checks >= ATTRIBUTION_MIN_ANSWERS && failedShare != null && failedShare > ATTRIBUTION_FAILED_SHARE,
                failedShare, ATTRIBUTION_FAILED_SHARE));
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.UNLABELLED,
                f.labelsOn() && f.unlabelled() >= UNLABELLED, f.unlabelled(), UNLABELLED));
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.LONG_CONVERSATION,
                f.longestMessages() >= LONG_MESSAGES || f.longestChars() >= LONG_CHARS,
                f.longestMessages(), LONG_MESSAGES));
        out.add(MemoryHealthFinding.of(MemoryHealthSignal.QUIET, false,
                f.lastQuestionAt() == null ? null : (double) Duration.between(f.lastQuestionAt(), now).toDays(),
                null));
        return List.copyOf(out);
    }

    /** RED when a red signal fired, else YELLOW when a yellow one did. A signal that only informs never counts. */
    public static MemoryHealthStatus status(List<MemoryHealthFinding> findings) {
        MemoryHealthStatus worst = MemoryHealthStatus.GREEN;
        for (MemoryHealthFinding finding : findings) {
            MemoryHealthStatus level = finding.signal().level();
            if (finding.fired() && level != null && level.compareTo(worst) > 0) {
                worst = level;
            }
        }
        return worst;
    }

    private static MemoryHealthFinding count(MemoryHealthSignal signal, long value, long limit) {
        return MemoryHealthFinding.of(signal, value >= limit, value, limit);
    }

    private static Double share(long part, long whole) {
        return whole <= 0 ? null : (double) part / whole;
    }
}
