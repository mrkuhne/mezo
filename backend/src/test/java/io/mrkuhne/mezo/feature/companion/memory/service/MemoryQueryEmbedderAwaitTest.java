package io.mrkuhne.mezo.feature.companion.memory.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.MemoryCandidateFusionTest;
import io.mrkuhne.mezo.feature.companion.memory.dto.QueryEmbedding;
import java.util.concurrent.CompletableFuture;
import org.junit.jupiter.api.Test;

/** Atlas 4.4 (mezo-r36n9.485.15): an embedding started early ends in a vector or in nothing, never in an error. */
class MemoryQueryEmbedderAwaitTest {

    private final MemoryQueryEmbedder embedder =
            new MemoryQueryEmbedder(null, MemoryCandidateFusionTest.properties(), null, null);

    @Test
    void testAwait_shouldUseTheReadyVector_whenItsBudgetIsAlreadyOver() {
        float[] vector = {1f};
        assertThat(embedder.await(started(CompletableFuture.completedFuture(vector)))).contains(vector);
    }

    @Test
    void testAwait_shouldGiveNothingAndStopIt_whenItsBudgetIsOverAndNothingCame() {
        CompletableFuture<float[]> never = new CompletableFuture<>();
        assertThat(embedder.await(started(never))).isEmpty();
        assertThat(never).isCancelled();
    }

    @Test
    void testAwait_shouldGiveNothing_whenTheProviderFailed() {
        assertThat(embedder.await(started(CompletableFuture.failedFuture(new IllegalArgumentException("down"))))).isEmpty();
    }

    private static QueryEmbedding started(CompletableFuture<float[]> vector) {
        return new QueryEmbedding("kérdés", vector, System.nanoTime() - 1);
    }
}
