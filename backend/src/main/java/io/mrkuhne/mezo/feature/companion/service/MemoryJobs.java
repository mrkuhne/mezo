package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.MemoryJobQuery;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Supplier;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Atlas 2.4 (mezo-r36n9.485.8, switch {@code durable-jobs}): the ledger of post-turn memory work. With the switch
 * on, a chat turn (or a forget) writes its jobs in its own transaction ({@link MemoryJobWriter}); the after-commit
 * listener runs a job through {@link #runFresh}; {@link MemoryJobRecovery} retries what a restart or a failure left.
 * Each consumer's write transaction calls {@link #firstWrite}, so a replay never writes a turn's output twice.
 *
 * <p>Off: every method is a no-op that answers "go ahead as before" — no {@code memory_job} read or write.
 */
@Slf4j
@Service
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryJobs {

    public static final String FACT_EXTRACTION = "FACT_EXTRACTION";
    public static final String PERSON_FACT_EXTRACTION = "PERSON_FACT_EXTRACTION";
    public static final String FORGET_PROPAGATION = "FORGET_PROPAGATION";

    /** Attempts before a job is abandoned. */
    static final int MAX_ATTEMPTS = 5;
    /** Wait after failed attempt n (1-based) before attempt n + 1. */
    static final List<Duration> BACKOFF = List.of(Duration.ofMinutes(1), Duration.ofMinutes(5), Duration.ofMinutes(30),
            Duration.ofHours(2));
    static final int ERROR_MAX = 300;

    private final AtlasMemoryProperties atlas;
    private final MemoryJobQuery query;
    private final Clock clock;

    public MemoryJobs(AtlasMemoryProperties atlas, MemoryJobQuery query, ObjectProvider<Clock> clock) {
        this.atlas = atlas;
        this.query = query;
        this.clock = clock.getIfAvailable(Clock::systemUTC);
    }

    /** Whether per-turn memory work goes through jobs. */
    public boolean active() {
        return atlas.durableJobs();
    }

    Instant now() {
        return clock.instant();
    }

    /** Inside the turn's (or the forget's) transaction: records the job. Off: nothing. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void enqueue(UUID owner, String kind, UUID sourceId, UUID refId, String payloadJson) {
        if (active() && owner != null && sourceId != null) {
            query.insert(owner, kind, sourceId, refId, payloadJson);
        }
    }

    /**
     * The after-commit fast path. With jobs on and a pending job for {@code (kind, sourceId)}: claims it, runs
     * {@code work} strictly (a failure throws and is recorded for a retry), marks it done. A job someone else already
     * holds or finished is left alone. Returns {@code false} when there is no job to run through — switch off, or
     * the turn has no job row — and the caller does the work the old way.
     */
    public boolean runFresh(String kind, UUID sourceId, Runnable work) {
        if (!active() || sourceId == null) {
            return false;
        }
        Optional<MemoryJobQuery.Job> claimed = query.claimPending(kind, sourceId, now());
        if (claimed.isEmpty()) {
            return query.find(kind, sourceId).isPresent(); // taken or finished: nothing to do; no row: old way
        }
        run(claimed.get(), work, this::now);
        return true;
    }

    /** Runs a claimed job's work and records the outcome at the clock's instant after it; never throws. */
    void run(MemoryJobQuery.Job job, Runnable work, Supplier<Instant> clock) {
        try {
            work.run();
            query.complete(job.id(), job.attempts(), clock.get());
        } catch (RuntimeException e) {
            failed(job, e, clock.get());
        }
    }

    /** A claimed job's work failed: retry after the backoff, or abandon it on the last attempt (one warn line). */
    void failed(MemoryJobQuery.Job job, Throwable e, Instant now) {
        String error = describe(e);
        if (job.attempts() >= MAX_ATTEMPTS) {
            query.fail(job.id(), job.attempts(), now, null, error);
            log.warn("Memory job {} {} abandoned after {} attempts: {}", job.kind(), job.id(), job.attempts(), error);
            return;
        }
        Duration wait = BACKOFF.get(Math.min(Math.max(job.attempts(), 1), BACKOFF.size()) - 1);
        query.fail(job.id(), job.attempts(), now, now.plus(wait), error);
        log.info("Memory job {} {} failed (attempt {}), retry in {}: {}", job.kind(), job.id(), job.attempts(), wait,
                error);
    }

    /** A job finished without doing anything (its feature is off, the turn is gone or must not be learned from). */
    void skip(MemoryJobQuery.Job job, Instant now) {
        query.complete(job.id(), job.attempts(), now);
    }

    /**
     * Inside the consumer's write transaction: whether this run may write the source's output. Marks the job done in
     * the same transaction, so a crash after the commit can never replay it. Off: always {@code true}, no query.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public boolean firstWrite(String kind, UUID sourceId) {
        if (!active() || sourceId == null) {
            return true;
        }
        boolean first = query.markWritten(kind, sourceId, now());
        if (!first) {
            log.info("Memory job {} for {} already wrote its output — this run writes nothing", kind, sourceId);
        }
        return first;
    }

    /**
     * Atlas 2.3 follow-up (mezo-r36n9.485.29): records what the turn's fact extraction did on its job — in the write
     * transaction (next to {@link #firstWrite}) or right after a run that wrote nothing; the next run replaces it, so a
     * replay never counts twice. Off, or no job row: nothing.
     */
    public void recordOutcome(UUID sourceId, MemoryTurnOutcome outcome) {
        recordOutcome(FACT_EXTRACTION, sourceId, outcome);
    }

    /** As {@link #recordOutcome(UUID, MemoryTurnOutcome)} for a named job kind (the person extraction records too). */
    public void recordOutcome(String kind, UUID sourceId, MemoryTurnOutcome outcome) {
        if (active() && sourceId != null) {
            query.recordOutcome(kind, sourceId, outcome.toJson());
        }
    }

    /**
     * Exception class names only (the thrown one and its root cause): a message can quote the prompt or the model's
     * answer, which carry the user's words — those never reach {@code last_error}.
     */
    static String describe(Throwable e) {
        Throwable root = e;
        while (root.getCause() != null && root.getCause() != root) {
            root = root.getCause();
        }
        String text = root == e ? e.getClass().getSimpleName()
                : e.getClass().getSimpleName() + " <- " + root.getClass().getSimpleName();
        return text.length() > ERROR_MAX ? text.substring(0, ERROR_MAX) : text;
    }
}
