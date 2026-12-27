package io.mrkuhne.mezo.feature.companion.eval;

import io.mrkuhne.mezo.feature.llmlog.service.LlmCallRecord;
import io.mrkuhne.mezo.feature.llmlog.service.LlmCallRecorder;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.function.BooleanSupplier;
import java.util.function.Supplier;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;

/**
 * Keeps every model call of a measured case in memory, uncut and per user (mezo-r36n9.534), and hands the record on to
 * the real recorder so the call log and its cost still get written.
 *
 * <p>Why not read the call log: it caps long texts and blanks the money and mail payloads, so the judge would check a
 * statement against a hole. Calls are keyed by the acting user because a case's after-the-answer work runs on other
 * threads while the next case is already being seeded; every case has its own fresh user.
 *
 * <p>Timing uses {@link System#nanoTime()} on purpose: {@link EvalClock} moves the wall clock, not this one.
 */
public final class CapturingLlmCallRecorder implements LlmCallRecorder {

    /** Calls made with no acting user (a cron-style call) are kept apart, never mixed into a case. */
    static final UUID NOBODY = new UUID(0L, 0L);

    private final LlmCallRecorder delegate;
    private final Supplier<UUID> actor;
    private final Map<UUID, List<ModelCall>> calls = new ConcurrentHashMap<>();
    private final Map<UUID, Long> lastCallAt = new ConcurrentHashMap<>();

    public CapturingLlmCallRecorder(LlmCallRecorder delegate, Supplier<UUID> actor) {
        this.delegate = delegate;
        this.actor = actor;
    }

    @Override
    public void record(LlmCallRecord record) {
        try {
            UUID user = actor.get();
            UUID key = user == null ? NOBODY : user;
            calls.computeIfAbsent(key, k -> new CopyOnWriteArrayList<>()).add(ModelCall.of(record));
            lastCallAt.put(key, System.nanoTime());
        } finally {
            delegate.record(record);
        }
    }

    /** The user's calls so far, in arrival order. */
    public List<ModelCall> callsOf(UUID user) {
        return List.copyOf(calls.getOrDefault(user, List.of()));
    }

    /** Drops what was captured for the user so far (the calls of seeding are not part of the case). */
    public void forget(UUID user) {
        calls.remove(user);
        lastCallAt.remove(user);
    }

    /**
     * Waits until the user has made no new call for {@code quiet} and {@code busy} is false, at most {@code max}, then
     * returns the calls. Background work of the case (fact extraction, titles, embeddings) is part of the case.
     *
     * @param busy true while work that may still call a model is running or queued
     */
    public List<ModelCall> awaitQuiet(UUID user, Duration quiet, Duration max, BooleanSupplier busy) {
        long start = System.nanoTime();
        long deadline = start + max.toNanos();
        while (true) {
            long now = System.nanoTime();
            long last = Math.max(start, lastCallAt.getOrDefault(user, start));
            if (now >= deadline || (now - last >= quiet.toNanos() && !busy.getAsBoolean())) {
                return callsOf(user);
            }
            try {
                Thread.sleep(200);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                return callsOf(user);
            }
        }
    }

    /**
     * Wraps whichever recorder the context built. A post-processor rather than a second {@code @Primary} bean: every
     * adapter then gets the capturing one without a circular reference to "the other" recorder.
     */
    @TestConfiguration
    public static class Wiring {

        @Bean
        static BeanPostProcessor capturingLlmCallRecorder() {
            return new BeanPostProcessor() {
                @Override
                public Object postProcessAfterInitialization(Object bean, String beanName) {
                    return bean instanceof LlmCallRecorder recorder && !(bean instanceof CapturingLlmCallRecorder)
                        ? new CapturingLlmCallRecorder(recorder, LlmActorContext::capture) : bean;
                }
            };
        }
    }
}
