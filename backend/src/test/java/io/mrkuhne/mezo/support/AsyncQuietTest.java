package io.mrkuhne.mezo.support;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;

/** mezo-r36n9.485.21: one idle look is not quiet; a run of unchanged ones is. */
class AsyncQuietTest {

    private final ThreadPoolTaskExecutor pool = new ThreadPoolTaskExecutor();

    @BeforeEach
    void start() {
        pool.setCorePoolSize(1);
        pool.initialize();
    }

    @AfterEach
    void stop() {
        pool.shutdown();
    }

    @Test
    void testSample_shouldNeedSeveralIdleLooksInARow() {
        AsyncQuiet quiet = new AsyncQuiet(pool, null);

        for (int i = 0; i < AsyncQuiet.SAMPLES; i++) {
            assertThat(quiet.sample()).as("look %d", i + 1).isFalse();
        }
        assertThat(quiet.sample()).isTrue();
    }

    @Test
    void testSample_shouldStartOver_whenATaskFinishedBetweenTwoIdleLooks() throws Exception {
        AsyncQuiet quiet = new AsyncQuiet(pool);
        for (int i = 0; i < AsyncQuiet.SAMPLES; i++) {
            quiet.sample();
        }
        pool.submit(() -> { }).get(5, TimeUnit.SECONDS);
        awaitCompleted(1);

        assertThat(quiet.sample()).as("work ran since the last look").isFalse();
    }

    @Test
    void testSample_shouldNotBeQuiet_whileATaskRunsOrWaits() throws Exception {
        CountDownLatch started = new CountDownLatch(1);
        CountDownLatch release = new CountDownLatch(1);
        pool.submit(() -> {
            started.countDown();
            release.await();
            return null;
        });
        assertThat(started.await(5, TimeUnit.SECONDS)).isTrue();
        AsyncQuiet quiet = new AsyncQuiet(pool);

        for (int i = 0; i < AsyncQuiet.SAMPLES * 3; i++) {
            assertThat(quiet.sample()).isFalse();
        }
        release.countDown();
    }

    private void awaitCompleted(long tasks) throws InterruptedException {
        long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(5);
        while (pool.getThreadPoolExecutor().getCompletedTaskCount() < tasks && System.nanoTime() < deadline) {
            Thread.sleep(5);
        }
    }
}
