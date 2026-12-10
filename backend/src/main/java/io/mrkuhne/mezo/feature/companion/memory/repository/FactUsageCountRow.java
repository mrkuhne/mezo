package io.mrkuhne.mezo.feature.companion.memory.repository;

import java.time.Instant;
import java.util.UUID;

/** One (fact, consumer policy, day-summary?) bucket of the fact-use aggregate (mezo-r36n9.319). */
public interface FactUsageCountRow {

    UUID getFactId();

    String getConsumerPolicy();

    Boolean getDaySummary();

    long getPicks();

    Instant getLastUsedAt();
}
