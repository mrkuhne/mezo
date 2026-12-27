package io.mrkuhne.mezo.feature.companion.memory.service;

import java.util.concurrent.atomic.AtomicInteger;
import org.springframework.stereotype.Component;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): how many chat recalls failed and were answered without the unified recall since the
 * last health check. Until now only a log line said so. Always there, so the chat path needs no switch to count; the
 * health check drains it into its stored row (a restart loses at most the last hour's count).
 */
@Component
public class RecallFallbackCounter {

    private final AtomicInteger sinceLastCheck = new AtomicInteger();

    public void increment() {
        sinceLastCheck.incrementAndGet();
    }

    /** The count since the previous call, which starts again from zero. */
    public int drain() {
        return sinceLastCheck.getAndSet(0);
    }
}
