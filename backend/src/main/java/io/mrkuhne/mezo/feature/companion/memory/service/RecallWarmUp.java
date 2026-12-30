package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.config.ConversationRecallProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.core.task.AsyncTaskExecutor;
import org.springframework.stereotype.Service;

/**
 * Atlas 4.4 (mezo-r36n9.485.15, switch {@code fast-recall}): the first question after a pause waited 1.3–2.2 s for its
 * embedding, a question right after another one 0.2 s. A kept connection takes away only a part of that — the
 * provider's own side is slower after a pause too — so opening the chat sends one real, tiny embedding ahead of the
 * question: a fixed neutral word, nothing of the owner's. At most one a minute per user and none within a minute of a
 * real question (the app also reads the messages after each answer), in the background; whatever happens to it, the chat
 * does not notice.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class RecallWarmUp {

    /** What the provider sees. Never anything personal. */
    public static final String NEUTRAL_WORD = "Atlas";
    static final long EVERY_NANOS = TimeUnit.MINUTES.toNanos(1);

    /** Its own operation, so the measured time of real questions stays theirs alone. */
    private static final LlmCallContext CALL_CONTEXT =
            LlmCallContext.of(AiFeature.RECALL, "recall_warm");

    private final EmbeddingPort embeddingPort;
    private final MemoryQueryEmbedder questions;
    private final AtlasMemoryProperties atlas;
    private final ConversationRecallProperties recall;
    private final LlmCallContextHolder llmCallContextHolder;
    @Qualifier("applicationTaskExecutor")
    private final AsyncTaskExecutor applicationTaskExecutor;

    private final ConcurrentHashMap<UUID, Long> warmedAt = new ConcurrentHashMap<>();

    /** The owner looks at his conversations: a question may follow in a few seconds. */
    public void chatOpened(UUID userId) {
        if (!atlas.fastRecall() || !recall.enabled() || questions.startedWithin(EVERY_NANOS)
                || !due(userId, System.nanoTime())) {
            return;
        }
        try {
            UUID actor = LlmActorContext.capture();
            applicationTaskExecutor.submit(() -> {
                try {
                    LlmActorContext.runAsCaptured(actor, () -> llmCallContextHolder.runWith(
                            CALL_CONTEXT, () -> embeddingPort.embedQuery(NEUTRAL_WORD)));
                } catch (RuntimeException e) {
                    log.info("Recall warm-up failed; the next question starts cold ({})", e.getClass().getSimpleName());
                }
            });
        } catch (RuntimeException e) {
            log.info("Recall warm-up could not be submitted ({})", e.getClass().getSimpleName());
        }
    }

    private boolean due(UUID userId, long now) {
        AtomicBoolean due = new AtomicBoolean();
        warmedAt.compute(userId, (id, last) -> {
            due.set(last == null || now - last >= EVERY_NANOS);
            return due.get() ? Long.valueOf(now) : last;
        });
        return due.get();
    }
}
