package io.mrkuhne.mezo.support;

import java.util.List;
import java.util.Objects;
import java.util.stream.Stream;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;

/**
 * mezo-r36n9.485.21: "the async pools are quiet", the ONE rule for every test that waits for them. One idle sample is
 * not enough: a task just taken off the queue is neither queued nor "active" until its worker locks it, so a single
 * check can say quiet while the task is about to run (seen on CI, mezo-r36n9.485.4). Quiet = every pool idle and no
 * task completed across {@link #SAMPLES} samples in a row. Call {@link #sample} in a loop with a short sleep.
 */
public final class AsyncQuiet {

    static final int SAMPLES = 3;

    private final List<ThreadPoolTaskExecutor> pools;
    private long seenCompleted = -1;
    private int quiet;

    /** {@code null} pools (a context without them) are ignored. */
    public AsyncQuiet(ThreadPoolTaskExecutor... pools) {
        this.pools = Stream.of(pools).filter(Objects::nonNull).toList();
    }

    /** Takes one sample; true once the pools have been quiet for long enough. */
    public boolean sample() {
        long completed = pools.stream().mapToLong(p -> p.getThreadPoolExecutor().getCompletedTaskCount()).sum();
        boolean idle = pools.stream().allMatch(p -> p.getActiveCount() == 0
                && p.getThreadPoolExecutor().getQueue().isEmpty());
        // the first sample only sets the count to compare with
        quiet = idle && (completed == seenCompleted) ? quiet + 1 : 0;
        seenCompleted = completed;
        return quiet >= SAMPLES;
    }
}
