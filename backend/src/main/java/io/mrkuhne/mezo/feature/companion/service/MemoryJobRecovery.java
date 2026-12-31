package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryJobQuery;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.function.Supplier;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Atlas 2.4 (mezo-r36n9.485.8, {@code durable-jobs}): finds the memory jobs nobody finished and runs them again —
 * pending ones whose after-commit hop never came (a restart), running ones whose runner died, failed ones whose
 * backoff passed — oldest first. A replay re-reads the turn by id and re-checks everything that may have changed
 * since: the turn forgotten (gone, or {@code extraction_blocked}), learning paused, the consumer switched off. Each
 * consumer's write transaction marks its job done ({@link MemoryJobs#firstWrite}), so a replay never writes twice.
 * Then retention: done jobs go after 14 days, abandoned ones after 90.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryJobRecovery {

    /** A pending job younger than this still belongs to its after-commit hop. */
    static final Duration PENDING_GRACE = Duration.ofMinutes(2);
    /** A running job older than this lost its runner (a crash mid-run). */
    static final Duration RUNNING_STALE = Duration.ofMinutes(10);
    static final int BATCH = 50;
    static final Duration DONE_RETENTION = Duration.ofDays(14);
    static final Duration ABANDONED_RETENTION = Duration.ofDays(90);

    private final MemoryJobs jobs;
    private final MemoryJobQuery query;
    private final AiMessageRepository messages;
    private final LearningPauseService learningPause;
    private final ObjectMapper objectMapper;
    private final ObjectProvider<FactExtractionListener> factListener;
    private final ObjectProvider<FactExtractionService> factExtraction;
    private final ObjectProvider<PersonFactExtractionListener> personFactListener;
    private final ObjectProvider<PersonFactExtractionService> personFactExtraction;
    private final ObjectProvider<ForgetPropagationListener> forgetPropagation;

    /**
     * One pass at {@code now}; returns the number of jobs it ran (finished, skipped or failed again). Off: nothing.
     * Each claim and outcome is stamped with {@code now} plus the time the pass has run so far, so a long pass neither
     * makes its late claims look stale nor collapses a backoff into "next tick".
     */
    public int sweep(Instant now) {
        if (!jobs.active()) {
            return 0;
        }
        long started = System.nanoTime();
        Instant staleBefore = now.minus(RUNNING_STALE);
        int abandoned = query.abandonExhausted(now, staleBefore, MemoryJobs.MAX_ATTEMPTS);
        if (abandoned > 0) {
            log.warn("Memory job recovery: {} job(s) abandoned — their runner died on the last attempt", abandoned);
        }
        int ran = 0;
        for (UUID id : query.due(now, now.minus(PENDING_GRACE), staleBefore, MemoryJobs.MAX_ATTEMPTS, BATCH)) {
            Instant at = now.plusNanos(System.nanoTime() - started);
            MemoryJobQuery.Job job = query.claimDue(id, at, now.minus(PENDING_GRACE), staleBefore,
                    MemoryJobs.MAX_ATTEMPTS).orElse(null);
            if (job == null) {
                continue; // someone else took it in between, or it is no longer due
            }
            ran++;
            try {
                replay(job, at, () -> now.plusNanos(System.nanoTime() - started));
            } catch (RuntimeException e) {
                jobs.failed(job, e, now.plusNanos(System.nanoTime() - started));
            }
        }
        int purged = query.purge(now.minus(DONE_RETENTION), now.minus(ABANDONED_RETENTION));
        if (ran > 0 || purged > 0) {
            log.info("Memory job recovery: {} job(s) run, {} finished job(s) purged", ran, purged);
        }
        return ran;
    }

    private void replay(MemoryJobQuery.Job job, Instant now, Supplier<Instant> clock) {
        switch (job.kind()) {
            case MemoryJobs.FACT_EXTRACTION -> replayTurn(job, now, clock, factListener.getIfAvailable() != null,
                    factExtraction.getIfAvailable() == null ? null
                            : (user, answer) -> factExtraction.getObject().extractFromTurn(job.owner(), user.getId(),
                                    user.getContent(), answer, true, true)); // Atlas 2.3: a replay never auto-learns
            case MemoryJobs.PERSON_FACT_EXTRACTION -> replayTurn(job, now, clock, personFactListener.getIfAvailable() != null,
                    personFactExtraction.getIfAvailable() == null ? null
                            : (user, answer) -> personFactExtraction.getObject().extractFromTurn(job.owner(),
                                    user.getId(), user.getContent(), answer, true));
            case MemoryJobs.FORGET_PROPAGATION -> {
                ForgetPropagationListener listener = forgetPropagation.getIfAvailable();
                if (listener == null) {
                    jobs.skip(job, now);
                    return;
                }
                ForgetPayload forgotten = forgetPayload(job.payload());
                jobs.run(job, () -> listener.replay(job.owner(), forgotten.days(), forgotten.vetoIds(),
                        forgotten.at()), clock);
            }
            default -> {
                log.warn("Memory job {} has an unknown kind {} — abandoned", job.id(), job.kind());
                query.fail(job.id(), job.attempts(), now, null, "unknown kind");
            }
        }
    }

    /** What a turn job does with the re-read turn: the user's row and Boop's answer ("" when it is gone). */
    private interface TurnWork {
        int run(AiMessageEntity user, String answer);
    }

    private void replayTurn(MemoryJobQuery.Job job, Instant now, Supplier<Instant> clock, boolean enabled,
                            TurnWork work) {
        if (!enabled || work == null) {
            jobs.skip(job, now); // the consumer was switched off since the turn
            return;
        }
        AiMessageEntity user = messages.findById(job.sourceId()).orElse(null);
        if (user == null || !job.owner().equals(user.getCreatedBy()) || user.isExtractionBlocked()) {
            log.info("Memory job {} {} skipped — the turn is gone or forgotten", job.kind(), job.id());
            jobs.skip(job, now);
            return;
        }
        // the record rule: made inside a pause, or replayed while one runs — nothing is learned
        if (learningPause.isPausedRecord(job.owner(), user.getCreatedAt())) {
            log.info("Memory job {} {} skipped — learning is paused", job.kind(), job.id());
            jobs.skip(job, now);
            return;
        }
        String answer = job.refId() == null ? "" : messages.findById(job.refId())
                .filter(a -> AiMessageEntity.ROLE_ASSISTANT.equals(a.getRole()))
                .map(AiMessageEntity::getContent).orElse("");
        jobs.run(job, () -> LlmActorContext.runAsCaptured(job.owner(), () -> work.run(user, answer)), clock);
    }

    /** A forget job's payload: its days and its own veto ids (never text). */
    private record ForgetPayload(Set<LocalDate> days, List<UUID> vetoIds, Instant at) {
    }

    private ForgetPayload forgetPayload(String payload) {
        Set<LocalDate> days = new HashSet<>();
        List<UUID> vetoIds = new ArrayList<>();
        Instant at = Instant.now(); // a job written before the time was stored
        if (payload != null && !payload.isBlank()) {
            JsonNode node = objectMapper.readTree(payload);
            for (JsonNode day : node.path("days")) {
                days.add(LocalDate.parse(day.asString()));
            }
            for (JsonNode id : node.path("vetoIds")) {
                vetoIds.add(UUID.fromString(id.asString()));
            }
            if (node.hasNonNull("at")) {
                at = Instant.parse(node.path("at").asString());
            }
        }
        return new ForgetPayload(days, vetoIds, at);
    }
}
