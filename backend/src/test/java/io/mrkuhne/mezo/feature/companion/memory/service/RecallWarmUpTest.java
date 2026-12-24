package io.mrkuhne.mezo.feature.companion.memory.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.config.ConversationRecallProperties;
import io.mrkuhne.mezo.feature.companion.memory.MemoryCandidateFusionTest;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasSwitches;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.Future;
import org.junit.jupiter.api.Test;
import org.springframework.core.task.AsyncTaskExecutor;

/** Atlas 4.4 (mezo-r36n9.485.15): opening the chat warms the embedding side — rarely, and with nothing personal. */
class RecallWarmUpTest {

    private final List<String> sent = new ArrayList<>();
    private final LlmCallContextHolder labels = new LlmCallContextHolder();
    private String operation;
    private boolean broken;

    private final EmbeddingPort provider = new EmbeddingPort() {
        @Override
        public List<float[]> embedDocuments(List<String> texts) {
            throw new UnsupportedOperationException();
        }

        @Override
        public float[] embedQuery(String text) {
            sent.add(text);
            operation = labels.get().operation();
            if (broken) {
                throw new IllegalArgumentException("provider down");
            }
            return new float[DIMENSIONS];
        }
    };

    private final MemoryQueryEmbedder questions =
            new MemoryQueryEmbedder(provider, MemoryCandidateFusionTest.properties(), labels, new Inline());

    @Test
    void testChatOpened_shouldSendOneNeutralWordPerMinuteAndUser() {
        RecallWarmUp warmUp = warmUp(true, "fast-recall");
        UUID owner = UUID.randomUUID();

        warmUp.chatOpened(owner);
        warmUp.chatOpened(owner);
        assertThat(sent).containsExactly(RecallWarmUp.NEUTRAL_WORD);
        assertThat(operation).isEqualTo("recall_warm");

        warmUp.chatOpened(UUID.randomUUID());
        assertThat(sent).hasSize(2);
    }

    @Test
    void testChatOpened_shouldSendNothing_rightAfterARealQuestion() {
        questions.embed("Mikor úsztam?");
        sent.clear();

        warmUp(true, "fast-recall").chatOpened(UUID.randomUUID());

        assertThat(sent).isEmpty();
    }

    @Test
    void testChatOpened_shouldSendNothing_whenTheSwitchOrTheRecallIsOff() {
        warmUp(true).chatOpened(UUID.randomUUID());
        warmUp(false, "fast-recall").chatOpened(UUID.randomUUID());
        assertThat(sent).isEmpty();
    }

    @Test
    void testChatOpened_shouldStaySilent_whenTheProviderFails() {
        broken = true;
        assertThatCode(() -> warmUp(true, "fast-recall").chatOpened(UUID.randomUUID())).doesNotThrowAnyException();
        assertThat(sent).hasSize(1);
    }

    private RecallWarmUp warmUp(boolean recall, String... switches) {
        return new RecallWarmUp(provider, questions, AtlasSwitches.only(switches), new ConversationRecallProperties(recall), labels,
                new Inline());
    }

    /** Runs the task at once, on the test's thread. */
    private static final class Inline implements AsyncTaskExecutor {
        @Override
        public void execute(Runnable task) {
            task.run();
        }

        @Override
        public Future<?> submit(Runnable task) {
            task.run();
            return CompletableFuture.completedFuture(null);
        }

        @Override
        public <T> Future<T> submit(Callable<T> task) {
            try {
                return CompletableFuture.completedFuture(task.call());
            } catch (Exception e) {
                return CompletableFuture.failedFuture(e);
            }
        }
    }
}
